// Verilator harness of x16_sim_top (x16_machine + x16_vram_sram + SRAM model).
//   Vx16_sim_top --rom FILE [--frames N] [--ppm PREFIX] [--key CODE@FRAME[:LEN]]... [--c02]
//                [--every N] [--dump ADDR:LEN@FRAME] [--wav FILE] [--trace-pc] [--text]
//                [--save FILE@FRAME] [--restore FILE] [--cycles N]
// Clocks by time: clk_sys 96 MHz, clk100 100 MHz and clk25 25 MHz (rising edges of the last two aligned).
// CPU memory as the board SDRAM will give it: the byte at mem_addr on mem_req, mem_rdata held.
//   0x000000 banked RAM (2 MB), 0x400000 ROM / cartridge banks (4 MB), 0x800000 low RAM (64 KB).
// --rom: the system ROM image (rom.bin, up to 512 KB) at 0x400000, a test ROM of 16 KB goes to bank 0
// (its vectors at the end). Frames: VERA 640 x 480 pixels while de, a frame per vs fall; each frame
// prints its CRC, --ppm writes PREFIX_NNN.ppm (every --every frames, default 1).
// --text prints the X16 text screen (VRAM $1B000, 128 x 2 bytes per row, 80 x 60) after the last frame.
// Keys: PS/2 set 2 codes in the MiSTer ps2_key format (bit 10 toggles per event, bit 9 = pressed,
// bit 8 = E0 prefix): CODE is hex (E0xx for extended keys), held LEN frames (default 3).
// --save writes the whole state at the start of FRAME, --restore continues from it.
#include "Vx16_sim_top.h"
#include "verilated.h"
#include "verilated_save.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include <string>
#include <vector>

static std::vector<uint8_t> mem(12u << 20);
struct Key { unsigned code; int frame, len; };
struct Dump { unsigned addr, len; int frame; };

static uint32_t crc32(const uint8_t *p, size_t n) {
	uint32_t c = 0xFFFFFFFF;
	for (size_t i = 0; i < n; i++) { c ^= p[i]; for (int k = 0; k < 8; k++) c = (c >> 1) ^ (0xEDB88320 & -(c & 1)); }
	return ~c;
}

int main(int argc, char **argv) {
	int frames = 10, every = 1, save_frame = -1;
	unsigned long long max_cycles = ~0ull;   // --cycles: stop after N clk_sys cycles
	bool c02 = false, text = false, trace_pc = false;
	std::string ppm, rom_file, wav, save_file, restore_file;
	std::vector<Key> keys;
	std::vector<Dump> dumps;
	for (int i = 1; i < argc; i++) {
		std::string a = argv[i];
		auto next = [&]() { if (i + 1 >= argc) { fprintf(stderr, "%s needs a value\n", a.c_str()); exit(2); } return std::string(argv[++i]); };
		if (a == "--frames") frames = atoi(next().c_str());
		else if (a == "--ppm") ppm = next();
		else if (a == "--every") every = atoi(next().c_str());
		else if (a == "--rom") rom_file = next();
		else if (a == "--c02") c02 = true;
		else if (a == "--cycles") max_cycles = strtoull(next().c_str(), nullptr, 0);
		else if (a == "--text") text = true;
		else if (a == "--trace-pc") trace_pc = true;
		else if (a == "--wav") wav = next();
		else if (a == "--key") { std::string v = next(); Key k{0, 0, 3}; sscanf(v.c_str(), "%x@%d:%d", &k.code, &k.frame, &k.len); keys.push_back(k); }
		else if (a == "--dump") { std::string v = next(); Dump d{0, 0, 0}; sscanf(v.c_str(), "%x:%x@%d", &d.addr, &d.len, &d.frame); dumps.push_back(d); }
		else if (a == "--save") { std::string v = next(); size_t at = v.rfind('@'); save_file = v.substr(0, at); save_frame = atoi(v.c_str() + at + 1); }
		else if (a == "--restore") restore_file = next();
		else { fprintf(stderr, "unknown option %s\n", a.c_str()); return 2; }
	}
	if (rom_file.empty() && restore_file.empty()) { fprintf(stderr, "--rom FILE needed\n"); return 2; }
	if (!rom_file.empty()) {
		FILE *f = fopen(rom_file.c_str(), "rb"); if (!f) { perror(rom_file.c_str()); return 2; }
		std::vector<uint8_t> r(512 * 1024); size_t n = fread(r.data(), 1, r.size(), f); fclose(f);
		memcpy(&mem[0x400000], r.data(), n);
		fprintf(stderr, "rom %s: %zu bytes\n", rom_file.c_str(), n);
	}

	Verilated::commandArgs(argc, argv);
	Vx16_sim_top *top = new Vx16_sim_top;
	top->cpu_65c02 = c02;
	top->mem_ready = 1;
	top->sd_img = 1;
	top->sdi_rx_data = 0xFF;
	top->spi_miso = 1;
	top->joy1 = 0;
	top->ps2_mouse = 0;
	top->rtc[0] = 0x28120000; top->rtc[1] = 0x00062611; top->rtc[2] = 0;   // 2026-11-28 12:00:00, Sat

	// time in ps: clk_sys half period 5208.33 (accumulated in 1/3 ps), clk100 5000, clk25 20000
	uint64_t t3 = 0, n_sys = 15625, n_100 = 30000, n_25 = 60000;   // next toggles (1/3 ps): clk100 rises at 30000, 60000 ..., clk25 at 60000, 180000 ...: aligned
	const uint64_t H_SYS = 15625, H_100 = 15000, H_25 = 60000;
	uint64_t sys_cycles = 0;
	int frame = 0, x = 0, y = 0;
	std::vector<uint8_t> fb(640 * 480 * 3, 0);
	bool vs_q = true, hs_q = true, de_q = false;
	unsigned key_state = 0;
	FILE *wf = nullptr; uint64_t wav_n = 0; uint64_t last_sample = 0;
	if (!wav.empty()) { wf = fopen(wav.c_str(), "wb"); if (wf) fseek(wf, 44, SEEK_SET); }
	uint8_t rdata = 0;

	if (!restore_file.empty()) {
		VerilatedRestore rs; rs.open(restore_file.c_str());
		rs >> *top;
		rs.read(mem.data(), mem.size());
		rs.read(&t3, sizeof t3); rs.read(&n_sys, sizeof n_sys); rs.read(&n_100, sizeof n_100); rs.read(&n_25, sizeof n_25);
		rs.read(&sys_cycles, sizeof sys_cycles); rs.read(&frame, sizeof frame); rs.read(&key_state, sizeof key_state);
		rs.read(&rdata, sizeof rdata);
		rs.close();
		fprintf(stderr, "restored %s at frame %d\n", restore_file.c_str(), frame);
	} else {
		top->reset = 1;
	}
	// --frames is the frame number to stop at (absolute, also after --restore)
	while (frame < frames && sys_cycles < max_cycles) {
		uint64_t tn = std::min(n_sys, std::min(n_100, n_25));
		t3 = tn;
		bool sys_rise = false, c25_rise = false;
		if (n_sys == tn) { top->clk_sys = !top->clk_sys; sys_rise = top->clk_sys; n_sys += H_SYS; }
		if (n_100 == tn) { top->clk100 = !top->clk100; n_100 += H_100; }
		if (n_25 == tn) { top->clk25 = !top->clk25; c25_rise = top->clk25; n_25 += H_25; }
		top->eval();

		if (sys_rise) {
			sys_cycles++;
			if (sys_cycles == 200) top->reset = 0;
			// CPU memory: the request of this clock answered at once, the byte held
			if (top->mem_req) {
				uint32_t a = top->mem_addr;
				uint32_t idx = (a & 0x800000) ? (0x800000 + (a & 0xFFFF)) : (a & 0x7FFFFF);
				if (top->mem_we) { if (!(a & 0x400000) || (a & 0x780000) >= 0x480000) mem[idx] = top->mem_wdata; }
				else rdata = mem[idx];
				// ROM banks 0-31 are read only (the machine does not ask writes there anyway)
			}
			top->mem_rdata = rdata;
			if (trace_pc && top->dbg_en)
				fprintf(stderr, "%llu a %04x %c d %02x rst %d sel %d pc %04x\n", (unsigned long long)sys_cycles,
					top->dbg_a, top->dbg_rwn ? 'r' : 'w', top->dbg_rwn ? top->dbg_di : 0,
					top->dbg_rst_n, top->dbg_c02, top->cpu_pc);
			if (wf && sys_cycles - last_sample >= 2000) {      // 48 kHz
				last_sample = sys_cycles;
				int l = (int16_t)top->vera_audio_l + (int16_t)top->ym_audio_l;
				int r = (int16_t)top->vera_audio_r + (int16_t)top->ym_audio_r;
				l = l > 32767 ? 32767 : l < -32768 ? -32768 : l; r = r > 32767 ? 32767 : r < -32768 ? -32768 : r;
				int16_t s[2] = {(int16_t)l, (int16_t)r}; fwrite(s, 2, 2, wf); wav_n++;
			}
		}
		if (c25_rise) {
			if (top->vga_de) {
				if (x < 640 && y < 480) {
					uint8_t *p = &fb[(y * 640 + x) * 3];
					p[0] = top->vga_r * 17; p[1] = top->vga_g * 17; p[2] = top->vga_b * 17;
				}
				x++;
			}
			if (de_q && !top->vga_de) { y++; x = 0; }
			de_q = top->vga_de;
			bool vs = top->vga_vs;
			if (vs_q && !vs) {           // the vsync pulse starts: the frame is complete
				printf("frame %d crc %08x pc %04x\n", frame, crc32(fb.data(), fb.size()), top->cpu_pc);
				fflush(stdout);
				if (!ppm.empty() && (frame % every) == 0) {
					char fn[512]; snprintf(fn, sizeof fn, "%s_%03d.ppm", ppm.c_str(), frame);
					FILE *f = fopen(fn, "wb"); if (f) { fprintf(f, "P6\n640 480\n255\n"); fwrite(fb.data(), 1, fb.size(), f); fclose(f); }
				}
				for (auto &d : dumps) if (d.frame == frame) {
					printf("dump %06x:", d.addr);
					for (unsigned k = 0; k < d.len; k++) printf(" %02x", mem[d.addr + k]);
					printf("\n");
				}
				frame++; y = 0; x = 0;
				// keys: a press at FRAME, the release LEN frames later
				for (auto &k : keys) {
					int ev = -1;
					if (frame == k.frame) ev = 1; else if (frame == k.frame + k.len) ev = 0;
					if (ev >= 0) {
						key_state ^= 0x400;
						unsigned v = (key_state & 0x400) | (ev ? 0x200 : 0) | ((k.code & 0xFF00) == 0xE000 ? 0x100 : 0) | (k.code & 0xFF);
						top->ps2_key = v;
					}
				}
				if (frame == save_frame) {
					VerilatedSave ss; ss.open(save_file.c_str());
					ss << *top;
					ss.write(mem.data(), mem.size());
					ss.write(&t3, sizeof t3); ss.write(&n_sys, sizeof n_sys); ss.write(&n_100, sizeof n_100); ss.write(&n_25, sizeof n_25);
					ss.write(&sys_cycles, sizeof sys_cycles); ss.write(&frame, sizeof frame); ss.write(&key_state, sizeof key_state);
					ss.write(&rdata, sizeof rdata);
					ss.close();
					fprintf(stderr, "saved %s at frame %d\n", save_file.c_str(), frame);
				}
			}
			vs_q = vs;
			hs_q = top->vga_hs;
		}
	}
	if (text) {
		// VRAM is the SRAM model: word address = byte address / 2
		for (int row = 0; row < 60; row++) {
			char line[81];
			for (int col = 0; col < 80; col++) {
				unsigned ba = 0x1B000 + row * 256 + col * 2;
				top->peek_addr = ba >> 1; top->eval();
				uint16_t w = top->peek_data;
				uint8_t c = (ba & 1) ? (w >> 8) : (w & 0xFF);
				// screen codes: 0x00-0x1F = @A-Z[..., 0x20-0x3F = punctuation / digits
				char ch = c < 0x20 ? (char)(c + 0x40) : c < 0x40 ? (char)c : c < 0x60 ? (char)(c + 0x20) : '.';
				if (c == 0x20) ch = ' ';
				line[col] = ch;
			}
			line[80] = 0;
			int e = 79; while (e >= 0 && line[e] == ' ') line[e--] = 0;
			printf("|%s\n", line);
		}
	}
	if (wf) {
		uint32_t data = wav_n * 4, rate = 48000;
		auto w32 = [&](uint32_t v) { fwrite(&v, 4, 1, wf); };
		auto w16 = [&](uint16_t v) { fwrite(&v, 2, 1, wf); };
		fseek(wf, 0, SEEK_SET); fwrite("RIFF", 1, 4, wf); w32(36 + data); fwrite("WAVEfmt ", 1, 8, wf);
		w32(16); w16(1); w16(2); w32(rate); w32(rate * 4); w16(4); w16(16); fwrite("data", 1, 4, wf); w32(data);
		fclose(wf);
	}
	fprintf(stderr, "%llu clk_sys cycles, %d frames\n", (unsigned long long)sys_cycles, frame);
	delete top;
	return 0;
}
