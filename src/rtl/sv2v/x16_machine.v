module via65c22 (
	clk,
	reset_n,
	cs,
	rwn,
	enable,
	ce,
	addr,
	di,
	do_o,
	pa_in,
	pa_out,
	pa_oe,
	pb_in,
	pb_out,
	pb_oe,
	ca1_in,
	ca2_in,
	cb1_in,
	cb2_in,
	irq_n
);
	reg _sv2v_0;
	input wire clk;
	input wire reset_n;
	input wire cs;
	input wire rwn;
	input wire enable;
	input wire ce;
	input wire [3:0] addr;
	input wire [7:0] di;
	output reg [7:0] do_o;
	input wire [7:0] pa_in;
	output wire [7:0] pa_out;
	output wire [7:0] pa_oe;
	input wire [7:0] pb_in;
	output wire [7:0] pb_out;
	output wire [7:0] pb_oe;
	input wire ca1_in;
	input wire ca2_in;
	input wire cb1_in;
	input wire cb2_in;
	output wire irq_n;
	reg [7:0] ora_r;
	reg [7:0] orb_r;
	reg [7:0] ddra_r;
	reg [7:0] ddrb_r;
	reg [7:0] t1_lat_lo_r;
	reg [7:0] t1_lat_hi_r;
	reg [7:0] t2_lat_lo_r;
	reg [7:0] sr_r;
	reg [7:0] acr_r;
	reg [7:0] pcr_r;
	reg [7:0] ifr_r;
	reg [6:0] ier_r;
	reg [15:0] t1_cnt_r;
	reg [15:0] t2_cnt_r;
	reg t1_running_r;
	reg t2_running_r;
	reg ca1_q;
	reg cb1_q;
	reg ca2_q;
	reg cb2_q;
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			ca1_q <= 1'b0;
			cb1_q <= 1'b0;
			ca2_q <= 1'b0;
			cb2_q <= 1'b0;
		end
		else begin
			ca1_q <= ca1_in;
			cb1_q <= cb1_in;
			ca2_q <= ca2_in;
			cb2_q <= cb2_in;
		end
	wire ca1_active_edge = (pcr_r[0] ? ~ca1_q & ca1_in : ca1_q & ~ca1_in);
	wire cb1_active_edge = (pcr_r[4] ? ~cb1_q & cb1_in : cb1_q & ~cb1_in);
	wire ca2_input_mode = (pcr_r[3:1] == 3'b000) || (pcr_r[3:1] == 3'b001);
	wire cb2_input_mode = (pcr_r[7:5] == 3'b000) || (pcr_r[7:5] == 3'b001);
	wire ca2_active_edge = ca2_input_mode & (pcr_r[2] ? ~ca2_q & ca2_in : ca2_q & ~ca2_in);
	wire cb2_active_edge = cb2_input_mode & (pcr_r[6] ? ~cb2_q & cb2_in : cb2_q & ~cb2_in);
	wire [7:0] pa_read = (ddra_r & ora_r) | (~ddra_r & pa_in);
	wire [7:0] pb_read = (ddrb_r & orb_r) | (~ddrb_r & pb_in);
	wire any_irq;
	assign any_irq = (ifr_r[6:0] & ier_r[6:0]) != 7'h00;
	assign irq_n = ~any_irq;
	always @(*) begin
		if (_sv2v_0)
			;
		case (addr)
			4'h0: do_o = pb_read;
			4'h1: do_o = pa_read;
			4'h2: do_o = ddrb_r;
			4'h3: do_o = ddra_r;
			4'h4: do_o = t1_cnt_r[7:0];
			4'h5: do_o = t1_cnt_r[15:8];
			4'h6: do_o = t1_lat_lo_r;
			4'h7: do_o = t1_lat_hi_r;
			4'h8: do_o = t2_cnt_r[7:0];
			4'h9: do_o = t2_cnt_r[15:8];
			4'ha: do_o = sr_r;
			4'hb: do_o = acr_r;
			4'hc: do_o = pcr_r;
			4'hd: do_o = {any_irq, ifr_r[6:0]};
			4'he: do_o = {1'b1, ier_r[6:0]};
			4'hf: do_o = pa_read;
			default: do_o = 8'h00;
		endcase
	end
	assign pa_out = ora_r;
	assign pa_oe = ddra_r;
	assign pb_out = orb_r;
	assign pb_oe = ddrb_r;
	wire bus_active = cs & enable;
	wire bus_read = bus_active & rwn;
	wire bus_write = cs & ~rwn;
	reg [6:0] ifr_set;
	always @(*) begin
		if (_sv2v_0)
			;
		ifr_set = 7'h00;
		if (ca1_active_edge)
			ifr_set[1] = 1'b1;
		if (ca2_active_edge)
			ifr_set[0] = 1'b1;
		if (cb1_active_edge)
			ifr_set[4] = 1'b1;
		if (cb2_active_edge)
			ifr_set[3] = 1'b1;
	end
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			ora_r <= 8'h00;
			orb_r <= 8'h00;
			ddra_r <= 8'h00;
			ddrb_r <= 8'h00;
			t1_lat_lo_r <= 8'h00;
			t1_lat_hi_r <= 8'h00;
			t2_lat_lo_r <= 8'h00;
			sr_r <= 8'h00;
			acr_r <= 8'h00;
			pcr_r <= 8'h00;
			ifr_r <= 8'h00;
			ier_r <= 7'h00;
			t1_cnt_r <= 16'hffff;
			t2_cnt_r <= 16'hffff;
			t1_running_r <= 1'b0;
			t2_running_r <= 1'b0;
		end
		else begin
			if (ce) begin
				if (t1_cnt_r == 16'h0000) begin
					if (t1_running_r)
						ifr_r[6] <= 1'b1;
					if (acr_r[6])
						t1_cnt_r <= {t1_lat_hi_r, t1_lat_lo_r};
					else begin
						t1_running_r <= 1'b0;
						t1_cnt_r <= 16'hffff;
					end
				end
				else
					t1_cnt_r <= t1_cnt_r - 16'h0001;
				if (t2_cnt_r == 16'h0000) begin
					if (t2_running_r) begin
						ifr_r[5] <= 1'b1;
						t2_running_r <= 1'b0;
					end
					t2_cnt_r <= 16'hffff;
				end
				else
					t2_cnt_r <= t2_cnt_r - 16'h0001;
			end
			if (ifr_set[0])
				ifr_r[0] <= 1'b1;
			if (ifr_set[1])
				ifr_r[1] <= 1'b1;
			if (ifr_set[3])
				ifr_r[3] <= 1'b1;
			if (ifr_set[4])
				ifr_r[4] <= 1'b1;
			if (bus_write)
				case (addr)
					4'h0: begin
						orb_r <= di;
						ifr_r[3] <= 1'b0;
						ifr_r[4] <= 1'b0;
					end
					4'h1: begin
						ora_r <= di;
						ifr_r[0] <= 1'b0;
						ifr_r[1] <= 1'b0;
					end
					4'h2: ddrb_r <= di;
					4'h3: ddra_r <= di;
					4'h4: t1_lat_lo_r <= di;
					4'h5: begin
						t1_lat_hi_r <= di;
						t1_cnt_r <= {di, t1_lat_lo_r};
						ifr_r[6] <= 1'b0;
						t1_running_r <= 1'b1;
					end
					4'h6: t1_lat_lo_r <= di;
					4'h7: begin
						t1_lat_hi_r <= di;
						ifr_r[6] <= 1'b0;
					end
					4'h8: t2_lat_lo_r <= di;
					4'h9: begin
						t2_cnt_r <= {di, t2_lat_lo_r};
						ifr_r[5] <= 1'b0;
						t2_running_r <= 1'b1;
					end
					4'ha: begin
						sr_r <= di;
						ifr_r[2] <= 1'b0;
					end
					4'hb: acr_r <= di;
					4'hc: pcr_r <= di;
					4'hd: ifr_r[6:0] <= ifr_r[6:0] & ~di[6:0];
					4'he:
						if (di[7])
							ier_r[6:0] <= ier_r[6:0] | di[6:0];
						else
							ier_r[6:0] <= ier_r[6:0] & ~di[6:0];
					4'hf: ora_r <= di;
					default:
						;
				endcase
			if (bus_read)
				case (addr)
					4'h0: begin
						ifr_r[3] <= 1'b0;
						ifr_r[4] <= 1'b0;
					end
					4'h1: begin
						ifr_r[0] <= 1'b0;
						ifr_r[1] <= 1'b0;
					end
					4'h4: ifr_r[6] <= 1'b0;
					4'h8: ifr_r[5] <= 1'b0;
					4'ha: ifr_r[2] <= 1'b0;
					default:
						;
				endcase
			ifr_r[7] <= 1'b0;
		end
	initial _sv2v_0 = 0;
endmodule
module smc_x16 (
	clk,
	reset_n,
	sda_bus,
	scl_bus,
	sda_drive_low,
	uart_byte,
	uart_byte_valid,
	power_off_req,
	reset_req,
	nmi_req,
	act_led_r,
	dbg_kbd_count,
	dbg_saw_start,
	dbg_saw_addr_match,
	dbg_saw_byte,
	dbg_saw_repeat,
	dbg_saw_stop,
	dbg_saw_tx,
	dbg_last_cmd,
	dbg_last_addr_byte,
	dbg_kbd_pop,
	dbg_tx_byte
);
	reg _sv2v_0;
	parameter [6:0] SLAVE_ADDR = 7'h42;
	input wire clk;
	input wire reset_n;
	input wire sda_bus;
	input wire scl_bus;
	output reg sda_drive_low;
	input wire [7:0] uart_byte;
	input wire uart_byte_valid;
	output reg power_off_req;
	output wire reset_req;
	output wire nmi_req;
	output reg [7:0] act_led_r;
	output wire [4:0] dbg_kbd_count;
	output reg dbg_saw_start;
	output reg dbg_saw_addr_match;
	output reg dbg_saw_byte;
	output reg dbg_saw_repeat;
	output reg dbg_saw_stop;
	output reg dbg_saw_tx;
	output reg [7:0] dbg_last_cmd;
	output reg [7:0] dbg_last_addr_byte;
	output wire dbg_kbd_pop;
	output wire [7:0] dbg_tx_byte;
	localparam [7:0] CMD_POW_OFF = 8'h01;
	localparam [7:0] CMD_RESET = 8'h02;
	localparam [7:0] CMD_NMI = 8'h03;
	localparam [7:0] CMD_SET_ACT_LED = 8'h05;
	localparam [7:0] CMD_GET_KEYCODE = 8'h07;
	localparam [7:0] CMD_ECHO = 8'h08;
	localparam [7:0] CMD_DBG_OUT = 8'h09;
	localparam [7:0] CMD_GET_FUSE_LOW = 8'h0a;
	localparam [7:0] CMD_GET_FUSE_LOCK = 8'h0b;
	localparam [7:0] CMD_GET_FUSE_EXT = 8'h0c;
	localparam [7:0] CMD_GET_FUSE_HIGH = 8'h0d;
	localparam [7:0] CMD_GET_KBD_STATUS = 8'h18;
	localparam [7:0] CMD_KBD_CMD1 = 8'h19;
	localparam [7:0] CMD_KBD_CMD2 = 8'h1a;
	localparam [7:0] CMD_KBD_INIT_STATE = 8'h1b;
	localparam [7:0] CMD_SET_MOUSE_ID = 8'h20;
	localparam [7:0] CMD_GET_MOUSE_MOV = 8'h21;
	localparam [7:0] CMD_GET_MOUSE_ID = 8'h22;
	localparam [7:0] CMD_GET_VER1 = 8'h30;
	localparam [7:0] CMD_GET_VER2 = 8'h31;
	localparam [7:0] CMD_GET_VER3 = 8'h32;
	localparam [7:0] CMD_SET_DFLT_READ_OP = 8'h40;
	localparam [7:0] CMD_GET_KEYCODE_FAST = 8'h41;
	localparam [7:0] CMD_GET_MOUSE_MOV_FAST = 8'h42;
	localparam [7:0] CMD_GET_PS2DATA_FAST = 8'h43;
	localparam [7:0] CMD_GET_BOOTLDR_VER = 8'h8e;
	localparam [7:0] CMD_BOOTLDR_START = 8'h8f;
	localparam [7:0] CMD_SET_FLASH_PAGE = 8'h90;
	localparam [7:0] CMD_READ_FLASH = 8'h91;
	localparam [7:0] CMD_WRITE_FLASH = 8'h92;
	localparam [7:0] CMD_FLASH_WRITE_MODE = 8'h93;
	reg [3:0] u_state;
	reg u_joy_is_b;
	reg [7:0] u_mouse_s;
	reg [7:0] u_mouse_dx;
	reg [7:0] u_mouse_dy;
	function automatic [7:0] ps2_to_ibm;
		input reg [7:0] sc;
		case (sc)
			8'h01: ps2_to_ibm = 8'd120;
			8'h03: ps2_to_ibm = 8'd116;
			8'h04: ps2_to_ibm = 8'd114;
			8'h05: ps2_to_ibm = 8'd112;
			8'h06: ps2_to_ibm = 8'd113;
			8'h07: ps2_to_ibm = 8'd123;
			8'h09: ps2_to_ibm = 8'd121;
			8'h0a: ps2_to_ibm = 8'd119;
			8'h0b: ps2_to_ibm = 8'd117;
			8'h0c: ps2_to_ibm = 8'd115;
			8'h0d: ps2_to_ibm = 8'd16;
			8'h0e: ps2_to_ibm = 8'd1;
			8'h11: ps2_to_ibm = 8'd60;
			8'h12: ps2_to_ibm = 8'd44;
			8'h14: ps2_to_ibm = 8'd58;
			8'h15: ps2_to_ibm = 8'd17;
			8'h16: ps2_to_ibm = 8'd2;
			8'h1a: ps2_to_ibm = 8'd46;
			8'h1b: ps2_to_ibm = 8'd32;
			8'h1c: ps2_to_ibm = 8'd31;
			8'h1d: ps2_to_ibm = 8'd18;
			8'h1e: ps2_to_ibm = 8'd3;
			8'h21: ps2_to_ibm = 8'd48;
			8'h22: ps2_to_ibm = 8'd47;
			8'h23: ps2_to_ibm = 8'd33;
			8'h24: ps2_to_ibm = 8'd19;
			8'h25: ps2_to_ibm = 8'd5;
			8'h26: ps2_to_ibm = 8'd4;
			8'h29: ps2_to_ibm = 8'd61;
			8'h2a: ps2_to_ibm = 8'd49;
			8'h2b: ps2_to_ibm = 8'd34;
			8'h2c: ps2_to_ibm = 8'd21;
			8'h2d: ps2_to_ibm = 8'd20;
			8'h2e: ps2_to_ibm = 8'd6;
			8'h31: ps2_to_ibm = 8'd51;
			8'h32: ps2_to_ibm = 8'd50;
			8'h33: ps2_to_ibm = 8'd36;
			8'h34: ps2_to_ibm = 8'd35;
			8'h35: ps2_to_ibm = 8'd22;
			8'h36: ps2_to_ibm = 8'd7;
			8'h3a: ps2_to_ibm = 8'd52;
			8'h3b: ps2_to_ibm = 8'd37;
			8'h3c: ps2_to_ibm = 8'd23;
			8'h3d: ps2_to_ibm = 8'd8;
			8'h3e: ps2_to_ibm = 8'd9;
			8'h41: ps2_to_ibm = 8'd53;
			8'h42: ps2_to_ibm = 8'd38;
			8'h43: ps2_to_ibm = 8'd24;
			8'h44: ps2_to_ibm = 8'd25;
			8'h45: ps2_to_ibm = 8'd11;
			8'h46: ps2_to_ibm = 8'd10;
			8'h49: ps2_to_ibm = 8'd54;
			8'h4a: ps2_to_ibm = 8'd55;
			8'h4b: ps2_to_ibm = 8'd39;
			8'h4c: ps2_to_ibm = 8'd40;
			8'h4d: ps2_to_ibm = 8'd26;
			8'h4e: ps2_to_ibm = 8'd12;
			8'h52: ps2_to_ibm = 8'd41;
			8'h54: ps2_to_ibm = 8'd27;
			8'h55: ps2_to_ibm = 8'd13;
			8'h58: ps2_to_ibm = 8'd30;
			8'h59: ps2_to_ibm = 8'd57;
			8'h5a: ps2_to_ibm = 8'd43;
			8'h5b: ps2_to_ibm = 8'd28;
			8'h5d: ps2_to_ibm = 8'd29;
			8'h66: ps2_to_ibm = 8'd15;
			8'h69: ps2_to_ibm = 8'd93;
			8'h6b: ps2_to_ibm = 8'd92;
			8'h6c: ps2_to_ibm = 8'd91;
			8'h70: ps2_to_ibm = 8'd99;
			8'h71: ps2_to_ibm = 8'd104;
			8'h72: ps2_to_ibm = 8'd98;
			8'h73: ps2_to_ibm = 8'd97;
			8'h74: ps2_to_ibm = 8'd102;
			8'h75: ps2_to_ibm = 8'd96;
			8'h76: ps2_to_ibm = 8'd110;
			8'h77: ps2_to_ibm = 8'd90;
			8'h78: ps2_to_ibm = 8'd122;
			8'h79: ps2_to_ibm = 8'd106;
			8'h7a: ps2_to_ibm = 8'd103;
			8'h7b: ps2_to_ibm = 8'd105;
			8'h7c: ps2_to_ibm = 8'd100;
			8'h7d: ps2_to_ibm = 8'd101;
			8'h7e: ps2_to_ibm = 8'd125;
			8'h83: ps2_to_ibm = 8'd118;
			default: ps2_to_ibm = 8'd0;
		endcase
	endfunction
	function automatic [7:0] ps2ext_to_ibm;
		input reg [7:0] sc;
		case (sc)
			8'h11: ps2ext_to_ibm = 8'd62;
			8'h14: ps2ext_to_ibm = 8'd64;
			8'h1f: ps2ext_to_ibm = 8'd59;
			8'h27: ps2ext_to_ibm = 8'd63;
			8'h2f: ps2ext_to_ibm = 8'd65;
			8'h69: ps2ext_to_ibm = 8'd81;
			8'h70: ps2ext_to_ibm = 8'd75;
			8'h71: ps2ext_to_ibm = 8'd76;
			8'h6b: ps2ext_to_ibm = 8'd79;
			8'h6c: ps2ext_to_ibm = 8'd80;
			8'h75: ps2ext_to_ibm = 8'd83;
			8'h72: ps2ext_to_ibm = 8'd84;
			8'h7d: ps2ext_to_ibm = 8'd85;
			8'h7a: ps2ext_to_ibm = 8'd86;
			8'h74: ps2ext_to_ibm = 8'd89;
			8'h4a: ps2ext_to_ibm = 8'd95;
			8'h5a: ps2ext_to_ibm = 8'd108;
			8'h7c: ps2ext_to_ibm = 8'd124;
			8'h15: ps2ext_to_ibm = 8'd126;
			8'h77: ps2ext_to_ibm = 8'd126;
			default: ps2ext_to_ibm = 8'd0;
		endcase
	endfunction
	reg mod_lctrl;
	reg mod_rctrl;
	reg mod_lalt;
	reg mod_ralt;
	reg kbd_reset_req;
	reg kbd_nmi_req;
	reg i2c_reset_req;
	reg i2c_nmi_req;
	assign reset_req = i2c_reset_req | kbd_reset_req;
	assign nmi_req = i2c_nmi_req | kbd_nmi_req;
	wire ctrl_alt_down = (mod_lctrl | mod_rctrl) & (mod_lalt | mod_ralt);
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			mod_lctrl <= 1'b0;
			mod_rctrl <= 1'b0;
			mod_lalt <= 1'b0;
			mod_ralt <= 1'b0;
			kbd_reset_req <= 1'b0;
			kbd_nmi_req <= 1'b0;
		end
		else begin
			kbd_reset_req <= 1'b0;
			kbd_nmi_req <= 1'b0;
			if (uart_byte_valid)
				case (u_state)
					4'd0:
						if (uart_byte == 8'h14)
							mod_lctrl <= 1'b1;
						else if (uart_byte == 8'h11)
							mod_lalt <= 1'b1;
						else if ((uart_byte == 8'h84) && ctrl_alt_down)
							kbd_nmi_req <= 1'b1;
					4'd3:
						if (uart_byte == 8'h14)
							mod_lctrl <= 1'b0;
						else if (uart_byte == 8'h11)
							mod_lalt <= 1'b0;
					4'd1:
						if (uart_byte == 8'h14)
							mod_rctrl <= 1'b1;
						else if (uart_byte == 8'h11)
							mod_ralt <= 1'b1;
						else if ((uart_byte == 8'h71) && ctrl_alt_down)
							kbd_reset_req <= 1'b1;
						else if (((uart_byte == 8'h7c) || (uart_byte == 8'h77)) && ctrl_alt_down)
							kbd_nmi_req <= 1'b1;
					4'd2:
						if (uart_byte == 8'h14)
							mod_rctrl <= 1'b0;
						else if (uart_byte == 8'h11)
							mod_ralt <= 1'b0;
					default:
						;
				endcase
		end
	localparam signed [31:0] KFIFO_DEPTH = 16;
	reg [7:0] kfifo [0:15];
	reg [4:0] kfifo_count;
	reg [3:0] kfifo_rd_ptr;
	reg [3:0] kfifo_wr_ptr;
	wire kfifo_empty = kfifo_count == 5'd0;
	function automatic signed [4:0] sv2v_cast_5_signed;
		input reg signed [4:0] inp;
		sv2v_cast_5_signed = inp;
	endfunction
	wire kfifo_full = kfifo_count == sv2v_cast_5_signed(KFIFO_DEPTH);
	reg [7:0] mouse_pkt [0:3];
	reg mouse_has_pkt;
	reg [7:0] joy_a;
	reg [7:0] joy_b;
	reg joy_b_seen;
	reg kbd_pop;
	reg mouse_pop;
	reg [7:0] tx_byte_pre;
	reg unused_state_sink;
	reg [7:0] xlated;
	reg is_release;
	reg push_key;
	reg push_mouse;
	reg push_joy_a;
	reg push_joy_b;
	always @(*) begin
		if (_sv2v_0)
			;
		push_key = 1'b0;
		push_mouse = 1'b0;
		push_joy_a = 1'b0;
		push_joy_b = 1'b0;
		xlated = 8'h00;
		is_release = 1'b0;
		if (uart_byte_valid)
			case (u_state)
				4'd0:
					if (uart_byte == 8'hff)
						;
					else if (uart_byte == 8'hfe)
						;
					else if (uart_byte == 8'hfd)
						;
					else if (uart_byte == 8'he0)
						;
					else if (uart_byte == 8'hf0)
						;
					else begin
						xlated = ps2_to_ibm(uart_byte);
						is_release = 1'b0;
						push_key = xlated != 8'h00;
					end
				4'd3: begin
					xlated = ps2_to_ibm(uart_byte);
					is_release = 1'b1;
					push_key = xlated != 8'h00;
				end
				4'd1:
					if (uart_byte == 8'hf0)
						;
					else begin
						xlated = ps2ext_to_ibm(uart_byte);
						is_release = 1'b0;
						push_key = xlated != 8'h00;
					end
				4'd2: begin
					xlated = ps2ext_to_ibm(uart_byte);
					is_release = 1'b1;
					push_key = xlated != 8'h00;
				end
				4'd7: push_mouse = 1'b1;
				4'd8: begin
					push_joy_a = ~u_joy_is_b;
					push_joy_b = u_joy_is_b;
				end
				default:
					;
			endcase
	end
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			u_state <= 4'd0;
			u_joy_is_b <= 1'b0;
			u_mouse_s <= 8'h00;
			u_mouse_dx <= 8'h00;
			u_mouse_dy <= 8'h00;
			kfifo_count <= 5'd0;
			kfifo_rd_ptr <= 4'd0;
			kfifo_wr_ptr <= 4'd0;
			mouse_has_pkt <= 1'b0;
			mouse_pkt[0] <= 8'h00;
			mouse_pkt[1] <= 8'h00;
			mouse_pkt[2] <= 8'h00;
			mouse_pkt[3] <= 8'h00;
			joy_a <= 8'h00;
			joy_b <= 8'h00;
			joy_b_seen <= 1'b0;
		end
		else begin
			if (uart_byte_valid)
				case (u_state)
					4'd0:
						if (uart_byte == 8'hff)
							u_state <= 4'd4;
						else if (uart_byte == 8'hfe) begin
							u_state <= 4'd8;
							u_joy_is_b <= 1'b0;
						end
						else if (uart_byte == 8'hfd) begin
							u_state <= 4'd8;
							u_joy_is_b <= 1'b1;
						end
						else if (uart_byte == 8'he0)
							u_state <= 4'd1;
						else if (uart_byte == 8'hf0)
							u_state <= 4'd3;
						else
							u_state <= 4'd0;
					4'd3: u_state <= 4'd0;
					4'd1: u_state <= (uart_byte == 8'hf0 ? 4'd2 : 4'd0);
					4'd2: u_state <= 4'd0;
					4'd4: begin
						u_mouse_s <= uart_byte;
						u_state <= 4'd5;
					end
					4'd5: begin
						u_mouse_dx <= uart_byte;
						u_state <= 4'd6;
					end
					4'd6: begin
						u_mouse_dy <= uart_byte;
						u_state <= 4'd7;
					end
					4'd7: u_state <= 4'd0;
					4'd8: u_state <= 4'd0;
					default: u_state <= 4'd0;
				endcase
			if (push_key && !kfifo_full) begin
				kfifo[kfifo_wr_ptr] <= {is_release, xlated[6:0]};
				kfifo_wr_ptr <= kfifo_wr_ptr + 4'd1;
			end
			if (push_mouse) begin
				mouse_pkt[0] <= u_mouse_s;
				mouse_pkt[1] <= u_mouse_dx;
				mouse_pkt[2] <= u_mouse_dy;
				mouse_pkt[3] <= uart_byte;
				mouse_has_pkt <= 1'b1;
			end
			if (push_joy_a)
				joy_a <= uart_byte;
			if (push_joy_b) begin
				joy_b <= uart_byte;
				joy_b_seen <= 1'b1;
			end
			case ({push_key && !kfifo_full, kbd_pop && !kfifo_empty})
				2'b10: kfifo_count <= kfifo_count + 5'd1;
				2'b01: kfifo_count <= kfifo_count - 5'd1;
				default:
					;
			endcase
			if (kbd_pop && !kfifo_empty)
				kfifo_rd_ptr <= kfifo_rd_ptr + 4'd1;
			if (mouse_pop)
				mouse_has_pkt <= 1'b0;
		end
	assign dbg_kbd_count = kfifo_count;
	assign dbg_kbd_pop = kbd_pop;
	assign dbg_tx_byte = tx_byte_pre;
	reg sda_s1;
	reg sda_s2;
	reg sda_s3;
	reg scl_s1;
	reg scl_s2;
	reg scl_s3;
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			sda_s1 <= 1'b1;
			sda_s2 <= 1'b1;
			sda_s3 <= 1'b1;
			scl_s1 <= 1'b1;
			scl_s2 <= 1'b1;
			scl_s3 <= 1'b1;
		end
		else begin
			sda_s1 <= sda_bus;
			sda_s2 <= sda_s1;
			sda_s3 <= sda_s2;
			scl_s1 <= scl_bus;
			scl_s2 <= scl_s1;
			scl_s3 <= scl_s2;
		end
	wire sda_q = sda_s2;
	wire scl_q = scl_s2;
	wire scl_rise = scl_s2 & ~scl_s3;
	wire scl_fall = ~scl_s2 & scl_s3;
	wire sda_rise = sda_s2 & ~sda_s3;
	wire sda_fall = ~sda_s2 & sda_s3;
	wire start_cond = sda_fall & scl_q;
	wire stop_cond = sda_rise & scl_q;
	reg [3:0] sstate;
	reg [7:0] shift;
	reg [3:0] bitcnt;
	reg rw_bit;
	reg got_cmd;
	reg [7:0] cur_cmd;
	reg first_wr_done;
	reg wrote_data;
	reg did_read;
	reg [7:0] default_request;
	reg [1:0] mouse_rd_idx;
	reg [2:0] ps2_rd_phase;
	reg [7:0] echo_byte_r;
	reg [7:0] mouse_req_id_r;
	reg [7:0] flash_page_r;
	reg [7:0] bootldr_ver_r;
	reg [7:0] kbd_status_r;
	localparam [7:0] FW_VER_MAJOR = 8'd48;
	localparam [7:0] FW_VER_MINOR = 8'd1;
	localparam [7:0] FW_VER_PATCH = 8'd0;
	wire [7:0] eff_cmd = (got_cmd ? cur_cmd : default_request);
	always @(*) begin
		if (_sv2v_0)
			;
		case (eff_cmd)
			CMD_GET_KEYCODE, CMD_GET_KEYCODE_FAST: tx_byte_pre = (kfifo_empty ? 8'h00 : kfifo[kfifo_rd_ptr]);
			CMD_GET_MOUSE_MOV, CMD_GET_MOUSE_MOV_FAST: tx_byte_pre = (mouse_has_pkt ? mouse_pkt[mouse_rd_idx] : 8'h00);
			CMD_GET_PS2DATA_FAST:
				case (ps2_rd_phase)
					3'd0: tx_byte_pre = (kfifo_empty ? 8'h00 : kfifo[kfifo_rd_ptr]);
					3'd1: tx_byte_pre = (mouse_has_pkt ? mouse_pkt[0] : 8'h00);
					3'd2: tx_byte_pre = (mouse_has_pkt ? mouse_pkt[1] : 8'h00);
					3'd3: tx_byte_pre = (mouse_has_pkt ? mouse_pkt[2] : 8'h00);
					default: tx_byte_pre = (mouse_has_pkt ? mouse_pkt[3] : 8'h00);
				endcase
			CMD_GET_KBD_STATUS: tx_byte_pre = kbd_status_r;
			CMD_KBD_INIT_STATE: tx_byte_pre = 8'h01;
			CMD_GET_MOUSE_ID: tx_byte_pre = 8'h03;
			CMD_GET_FUSE_LOW: tx_byte_pre = 8'hf1;
			CMD_GET_FUSE_LOCK: tx_byte_pre = 8'hff;
			CMD_GET_FUSE_EXT: tx_byte_pre = 8'hfe;
			CMD_GET_FUSE_HIGH: tx_byte_pre = 8'hd4;
			CMD_GET_VER1: tx_byte_pre = FW_VER_MAJOR;
			CMD_GET_VER2: tx_byte_pre = FW_VER_MINOR;
			CMD_GET_VER3: tx_byte_pre = FW_VER_PATCH;
			CMD_ECHO: tx_byte_pre = echo_byte_r;
			CMD_DBG_OUT: tx_byte_pre = 8'h00;
			CMD_GET_BOOTLDR_VER: tx_byte_pre = 8'hff;
			CMD_READ_FLASH: tx_byte_pre = 8'hff;
			CMD_FLASH_WRITE_MODE: tx_byte_pre = 8'h00;
			default: tx_byte_pre = 8'h00;
		endcase
		tx_byte_pre = tx_byte_pre ^ {8 {unused_state_sink & 1'b0}};
	end
	reg [7:0] tx_shift;
	reg [1:0] mouse_next_idx;
	reg [7:0] mouse_next_byte;
	reg [7:0] tx_byte_next;
	always @(*) begin
		if (_sv2v_0)
			;
		mouse_next_idx = mouse_rd_idx + 2'd1;
		mouse_next_byte = mouse_pkt[mouse_next_idx];
		case (eff_cmd)
			CMD_GET_KEYCODE, CMD_GET_KEYCODE_FAST: tx_byte_next = 8'h00;
			CMD_GET_MOUSE_MOV, CMD_GET_MOUSE_MOV_FAST: tx_byte_next = (mouse_has_pkt ? mouse_next_byte : 8'h00);
			CMD_GET_PS2DATA_FAST:
				case (ps2_rd_phase)
					3'd0: tx_byte_next = (mouse_has_pkt ? mouse_pkt[0] : 8'h00);
					3'd1: tx_byte_next = (mouse_has_pkt ? mouse_pkt[1] : 8'h00);
					3'd2: tx_byte_next = (mouse_has_pkt ? mouse_pkt[2] : 8'h00);
					3'd3: tx_byte_next = (mouse_has_pkt ? mouse_pkt[3] : 8'h00);
					default: tx_byte_next = (kfifo_empty ? 8'h00 : kfifo[kfifo_rd_ptr]);
				endcase
			default: tx_byte_next = tx_byte_pre;
		endcase
	end
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			sstate <= 4'd0;
			shift <= 8'h00;
			bitcnt <= 4'h0;
			rw_bit <= 1'b0;
			got_cmd <= 1'b0;
			cur_cmd <= 8'h00;
			first_wr_done <= 1'b0;
			wrote_data <= 1'b0;
			did_read <= 1'b0;
			default_request <= CMD_GET_KEYCODE_FAST;
			mouse_rd_idx <= 2'd0;
			ps2_rd_phase <= 3'd0;
			echo_byte_r <= 8'h00;
			mouse_req_id_r <= 8'h04;
			flash_page_r <= 8'h00;
			bootldr_ver_r <= 8'hff;
			kbd_status_r <= 8'hfa;
			sda_drive_low <= 1'b0;
			tx_shift <= 8'h00;
			kbd_pop <= 1'b0;
			mouse_pop <= 1'b0;
			power_off_req <= 1'b0;
			i2c_reset_req <= 1'b0;
			i2c_nmi_req <= 1'b0;
			act_led_r <= 8'h00;
			dbg_saw_start <= 1'b0;
			dbg_saw_addr_match <= 1'b0;
			dbg_saw_byte <= 1'b0;
			dbg_saw_repeat <= 1'b0;
			dbg_saw_stop <= 1'b0;
			dbg_saw_tx <= 1'b0;
			dbg_last_cmd <= 8'h00;
			dbg_last_addr_byte <= 8'h00;
		end
		else begin
			kbd_pop <= 1'b0;
			mouse_pop <= 1'b0;
			power_off_req <= 1'b0;
			i2c_reset_req <= 1'b0;
			i2c_nmi_req <= 1'b0;
			if (stop_cond) begin
				if (sstate != 4'd0)
					dbg_saw_stop <= 1'b1;
				sstate <= 4'd0;
				sda_drive_low <= 1'b0;
				if (did_read || wrote_data)
					got_cmd <= 1'b0;
				first_wr_done <= 1'b0;
				wrote_data <= 1'b0;
				did_read <= 1'b0;
				bitcnt <= 4'h0;
				shift <= 8'h00;
				mouse_rd_idx <= 2'd0;
				ps2_rd_phase <= 3'd0;
			end
			else if (start_cond) begin
				dbg_saw_start <= 1'b1;
				if (sstate != 4'd0)
					dbg_saw_repeat <= 1'b1;
				sstate <= 4'd1;
				if (did_read || wrote_data)
					got_cmd <= 1'b0;
				first_wr_done <= 1'b0;
				wrote_data <= 1'b0;
				did_read <= 1'b0;
				bitcnt <= 4'h0;
				shift <= 8'h00;
				sda_drive_low <= 1'b0;
				mouse_rd_idx <= 2'd0;
				ps2_rd_phase <= 3'd0;
			end
			else
				case (sstate)
					4'd0:
						;
					4'd1:
						if (scl_rise) begin
							shift <= {shift[6:0], sda_q};
							bitcnt <= bitcnt + 4'h1;
							if (bitcnt == 4'h7) begin
								dbg_last_addr_byte <= {shift[6:0], sda_q};
								if (shift[6:0] == SLAVE_ADDR) begin
									rw_bit <= sda_q;
									dbg_saw_addr_match <= 1'b1;
									sstate <= 4'd2;
								end
								else
									sstate <= 4'd0;
							end
						end
					4'd2:
						if (scl_fall && !sda_drive_low)
							sda_drive_low <= 1'b1;
						else if (scl_fall && sda_drive_low) begin
							shift <= 8'h00;
							if (rw_bit) begin
								sda_drive_low <= ~tx_byte_pre[7];
								tx_shift <= {tx_byte_pre[6:0], 1'b0};
								bitcnt <= 4'h1;
								did_read <= 1'b1;
								sstate <= 4'd5;
							end
							else begin
								sda_drive_low <= 1'b0;
								bitcnt <= 4'h0;
								sstate <= 4'd3;
							end
						end
					4'd3:
						if (scl_rise) begin
							shift <= {shift[6:0], sda_q};
							bitcnt <= bitcnt + 4'h1;
							if (bitcnt == 4'h7)
								sstate <= 4'd4;
						end
					4'd4:
						if (scl_fall && !sda_drive_low) begin
							dbg_saw_byte <= 1'b1;
							if (!first_wr_done) begin
								first_wr_done <= 1'b1;
								cur_cmd <= shift;
								got_cmd <= 1'b1;
								dbg_last_cmd <= shift;
							end
							else begin
								wrote_data <= 1'b1;
								case (cur_cmd)
									CMD_POW_OFF:
										if (shift == 8'h00)
											power_off_req <= 1'b1;
									CMD_RESET:
										if (shift == 8'h00)
											i2c_reset_req <= 1'b1;
									CMD_NMI:
										if (shift == 8'h00)
											i2c_nmi_req <= 1'b1;
									CMD_SET_ACT_LED: act_led_r <= shift;
									CMD_ECHO: echo_byte_r <= shift;
									CMD_DBG_OUT:
										;
									CMD_KBD_CMD1, CMD_KBD_CMD2: kbd_status_r <= 8'hfa;
									CMD_SET_MOUSE_ID: mouse_req_id_r <= shift;
									CMD_SET_DFLT_READ_OP: default_request <= shift;
									CMD_BOOTLDR_START:
										;
									CMD_SET_FLASH_PAGE: flash_page_r <= shift;
									CMD_WRITE_FLASH:
										;
									CMD_FLASH_WRITE_MODE:
										;
									CMD_GET_BOOTLDR_VER: bootldr_ver_r <= shift;
									default:
										;
								endcase
							end
							sda_drive_low <= 1'b1;
						end
						else if (scl_fall && sda_drive_low) begin
							sda_drive_low <= 1'b0;
							bitcnt <= 4'h0;
							shift <= 8'h00;
							sstate <= 4'd3;
						end
					4'd5:
						if (scl_fall) begin
							dbg_saw_tx <= 1'b1;
							sda_drive_low <= ~tx_shift[7];
							tx_shift <= {tx_shift[6:0], 1'b0};
							bitcnt <= bitcnt + 4'h1;
							if (bitcnt == 4'h7)
								sstate <= 4'd6;
						end
					4'd6:
						if (scl_fall) begin
							sda_drive_low <= 1'b0;
							sstate <= 4'd7;
						end
					4'd7:
						if (scl_rise) begin
							case (eff_cmd)
								CMD_GET_KEYCODE, CMD_GET_KEYCODE_FAST:
									if (!kfifo_empty)
										kbd_pop <= 1'b1;
								CMD_GET_MOUSE_MOV, CMD_GET_MOUSE_MOV_FAST:
									if (mouse_rd_idx == 2'd3) begin
										if (mouse_has_pkt)
											mouse_pop <= 1'b1;
										mouse_rd_idx <= 2'd0;
									end
									else
										mouse_rd_idx <= mouse_rd_idx + 2'd1;
								CMD_GET_PS2DATA_FAST:
									if (ps2_rd_phase == 3'd0) begin
										if (!kfifo_empty)
											kbd_pop <= 1'b1;
										ps2_rd_phase <= 3'd1;
									end
									else if (ps2_rd_phase == 3'd4) begin
										if (mouse_has_pkt)
											mouse_pop <= 1'b1;
										ps2_rd_phase <= 3'd0;
									end
									else
										ps2_rd_phase <= ps2_rd_phase + 3'd1;
								default:
									;
							endcase
							if (sda_q == 1'b0) begin
								tx_shift <= tx_byte_next;
								bitcnt <= 4'h0;
								sstate <= 4'd5;
							end
							else
								sstate <= 4'd0;
						end
					default: sstate <= 4'd0;
				endcase
		end
	always @(*) begin
		if (_sv2v_0)
			;
		unused_state_sink = ^{joy_a, joy_b, joy_b_seen, mouse_req_id_r, flash_page_r, bootldr_ver_r};
	end
	initial _sv2v_0 = 0;
endmodule
module rtc_x16 (
	clk,
	reset_n,
	sda_bus,
	scl_bus,
	sda_drive_low,
	hps_rtc,
	nv_we,
	nv_addr,
	nv_wdata,
	nv_snoop_we,
	nv_snoop_addr,
	nv_snoop_data,
	nv_dirty_toggle
);
	reg _sv2v_0;
	parameter [6:0] SLAVE_ADDR = 7'h6f;
	parameter integer CLK_HZ = 8000000;
	input wire clk;
	input wire reset_n;
	input wire sda_bus;
	input wire scl_bus;
	output reg sda_drive_low;
	input wire [64:0] hps_rtc;
	input wire nv_we;
	input wire [6:0] nv_addr;
	input wire [7:0] nv_wdata;
	output wire nv_snoop_we;
	output wire [6:0] nv_snoop_addr;
	output wire [7:0] nv_snoop_data;
	output reg nv_dirty_toggle;
	reg [7:0] r_sec;
	reg [7:0] r_min;
	reg [7:0] r_hour;
	reg [7:0] r_date;
	reg [7:0] r_month;
	reg [7:0] r_year;
	reg [2:0] r_wkday;
	reg st = 1'b1;
	reg cpu_set = 1'b0;
	reg [2:0] rtctgl_s = 3'b000;
	always @(posedge clk) rtctgl_s <= {rtctgl_s[1:0], hps_rtc[64]};
	wire hps_update = rtctgl_s[2] != rtctgl_s[1];
	function automatic [7:0] bcd_inc;
		input reg [7:0] v;
		bcd_inc = (v[3:0] == 4'd9 ? {v[7:4] + 4'd1, 4'd0} : v + 8'd1);
	endfunction
	wire leap = (({1'b0, r_year[5:4]} + r_year[1:0]) & 2'b11) == 2'b00;
	reg [7:0] dim;
	always @(*) begin
		if (_sv2v_0)
			;
		case (r_month)
			8'h04, 8'h06, 8'h09, 8'h11: dim = 8'h30;
			8'h02: dim = (leap ? 8'h29 : 8'h28);
			default: dim = 8'h31;
		endcase
	end
	reg [22:0] div1hz = 23'd0;
	wire sec_tick = div1hz == (CLK_HZ - 1);
	reg twr;
	reg [2:0] twaddr;
	reg [7:0] twdata;
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			r_sec <= 8'h00;
			r_min <= 8'h00;
			r_hour <= 8'h00;
			r_wkday <= 3'd1;
			r_date <= 8'h01;
			r_month <= 8'h01;
			r_year <= 8'h00;
			st <= 1'b1;
			cpu_set <= 1'b0;
			div1hz <= 23'd0;
		end
		else begin
			div1hz <= (sec_tick ? 23'd0 : div1hz + 23'd1);
			if (twr) begin
				cpu_set <= 1'b1;
				case (twaddr)
					3'd0: begin
						r_sec <= {1'b0, twdata[6:0]};
						st <= twdata[7];
						div1hz <= 23'd0;
					end
					3'd1: r_min <= twdata;
					3'd2: r_hour <= twdata & 8'h3f;
					3'd3: r_wkday <= twdata[2:0];
					3'd4: r_date <= twdata;
					3'd5: r_month <= twdata & 8'h1f;
					default: r_year <= twdata;
				endcase
			end
			else if (hps_update && !cpu_set) begin
				r_sec <= hps_rtc[7:0];
				r_min <= hps_rtc[15:8];
				r_hour <= hps_rtc[23:16];
				r_date <= hps_rtc[31:24];
				r_month <= hps_rtc[39:32];
				r_year <= hps_rtc[47:40];
				r_wkday <= hps_rtc[50:48] + 3'd1;
				st <= 1'b1;
			end
			else if (sec_tick && st) begin
				if (r_sec != 8'h59)
					r_sec <= bcd_inc(r_sec);
				else begin
					r_sec <= 8'h00;
					if (r_min != 8'h59)
						r_min <= bcd_inc(r_min);
					else begin
						r_min <= 8'h00;
						if (r_hour != 8'h23)
							r_hour <= bcd_inc(r_hour);
						else begin
							r_hour <= 8'h00;
							r_wkday <= (r_wkday == 3'd7 ? 3'd1 : r_wkday + 3'd1);
							if (r_date != dim)
								r_date <= bcd_inc(r_date);
							else begin
								r_date <= 8'h01;
								if (r_month != 8'h12)
									r_month <= bcd_inc(r_month);
								else begin
									r_month <= 8'h01;
									r_year <= (r_year == 8'h99 ? 8'h00 : bcd_inc(r_year));
								end
							end
						end
					end
				end
			end
		end
	reg [7:0] mem [0:88];
	initial begin : sv2v_autoblock_1
		integer i;
		for (i = 0; i < 89; i = i + 1)
			mem[i] = 8'h00;
		mem[88] = 8'hff;
	end
	reg [7:0] reg_ptr;
	wire mem_we;
	wire [7:0] mem_wdata;
	reg [7:0] mem_rdata;
	wire [6:0] mem_addr = reg_ptr[6:0] - 7'd7;
	always @(posedge clk) begin
		if (mem_we)
			mem[mem_addr] <= mem_wdata;
		else if (nv_we)
			mem[nv_addr] <= nv_wdata;
		mem_rdata <= mem[mem_addr];
	end
	assign nv_snoop_we = mem_we;
	assign nv_snoop_addr = mem_addr;
	assign nv_snoop_data = mem_wdata;
	initial nv_dirty_toggle = 1'b0;
	always @(posedge clk)
		if (mem_we)
			nv_dirty_toggle <= ~nv_dirty_toggle;
	reg [7:0] rd_data;
	always @(*) begin
		if (_sv2v_0)
			;
		case (reg_ptr)
			8'h00: rd_data = {st, r_sec[6:0]};
			8'h01: rd_data = r_min;
			8'h02: rd_data = r_hour;
			8'h03: rd_data = {2'b00, st, 2'b01, r_wkday};
			8'h04: rd_data = r_date;
			8'h05: rd_data = r_month;
			8'h06: rd_data = r_year;
			default: rd_data = (reg_ptr <= 8'h5f ? mem_rdata : 8'h00);
		endcase
	end
	wire [7:0] ptr_next = (reg_ptr == 8'h5f ? 8'h00 : reg_ptr + 8'd1);
	reg sda_s1;
	reg sda_s2;
	reg sda_s3;
	reg scl_s1;
	reg scl_s2;
	reg scl_s3;
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			sda_s1 <= 1'b1;
			sda_s2 <= 1'b1;
			sda_s3 <= 1'b1;
			scl_s1 <= 1'b1;
			scl_s2 <= 1'b1;
			scl_s3 <= 1'b1;
		end
		else begin
			sda_s1 <= sda_bus;
			sda_s2 <= sda_s1;
			sda_s3 <= sda_s2;
			scl_s1 <= scl_bus;
			scl_s2 <= scl_s1;
			scl_s3 <= scl_s2;
		end
	wire sda = sda_s2;
	wire scl = scl_s2;
	wire scl_rise = scl_s2 & ~scl_s3;
	wire scl_fall = ~scl_s2 & scl_s3;
	wire start_cond = (~sda_s2 & sda_s3) & scl;
	wire stop_cond = (sda_s2 & ~sda_s3) & scl;
	reg [3:0] state;
	reg [7:0] shift;
	reg [7:0] rd_shift;
	reg [3:0] bitcnt;
	reg rw_bit;
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			state <= 4'd0;
			shift <= 8'h00;
			rd_shift <= 8'h00;
			bitcnt <= 4'h0;
			rw_bit <= 1'b0;
			reg_ptr <= 8'h00;
			sda_drive_low <= 1'b0;
			twr <= 1'b0;
			twaddr <= 3'd0;
			twdata <= 8'h00;
		end
		else begin
			twr <= 1'b0;
			if (stop_cond) begin
				state <= 4'd0;
				sda_drive_low <= 1'b0;
			end
			else if (start_cond) begin
				state <= 4'd1;
				bitcnt <= 4'h0;
				shift <= 8'h00;
				sda_drive_low <= 1'b0;
			end
			else
				case (state)
					4'd0:
						;
					4'd1:
						if (scl_rise) begin
							shift <= {shift[6:0], sda};
							bitcnt <= bitcnt + 4'h1;
							if (bitcnt == 4'h7) begin
								if (shift[6:0] == SLAVE_ADDR) begin
									rw_bit <= sda;
									state <= 4'd2;
								end
								else
									state <= 4'd0;
							end
						end
					4'd2:
						if (scl_fall && !sda_drive_low)
							sda_drive_low <= 1'b1;
						else if (scl_fall && sda_drive_low) begin
							sda_drive_low <= 1'b0;
							bitcnt <= 4'h0;
							shift <= 8'h00;
							if (rw_bit) begin
								rd_shift <= rd_data;
								reg_ptr <= ptr_next;
								sda_drive_low <= ~rd_data[7];
								bitcnt <= 4'h1;
								state <= 4'd7;
							end
							else
								state <= 4'd3;
						end
					4'd3:
						if (scl_rise) begin
							shift <= {shift[6:0], sda};
							bitcnt <= bitcnt + 4'h1;
							if (bitcnt == 4'h7) begin
								reg_ptr <= {shift[6:0], sda};
								state <= 4'd4;
							end
						end
					4'd4:
						if (scl_fall && !sda_drive_low)
							sda_drive_low <= 1'b1;
						else if (scl_fall && sda_drive_low) begin
							sda_drive_low <= 1'b0;
							bitcnt <= 4'h0;
							shift <= 8'h00;
							state <= 4'd5;
						end
					4'd5:
						if (scl_rise) begin
							shift <= {shift[6:0], sda};
							bitcnt <= bitcnt + 4'h1;
							if (bitcnt == 4'h7) begin
								if (reg_ptr <= 8'h06) begin
									twr <= 1'b1;
									twaddr <= reg_ptr[2:0];
									twdata <= {shift[6:0], sda};
								end
								reg_ptr <= ptr_next;
								state <= 4'd6;
							end
						end
					4'd6:
						if (scl_fall && !sda_drive_low)
							sda_drive_low <= 1'b1;
						else if (scl_fall && sda_drive_low) begin
							sda_drive_low <= 1'b0;
							bitcnt <= 4'h0;
							state <= 4'd5;
						end
					4'd7:
						if (scl_fall) begin
							if (bitcnt == 4'h8) begin
								sda_drive_low <= 1'b0;
								state <= 4'd8;
							end
							else begin
								sda_drive_low <= ~rd_shift[7 - bitcnt[2:0]];
								bitcnt <= bitcnt + 4'h1;
							end
						end
					4'd8: begin
						if (scl_fall)
							sda_drive_low <= 1'b0;
						if (scl_rise) begin
							if (sda)
								state <= 4'd0;
							else begin
								rd_shift <= rd_data;
								reg_ptr <= ptr_next;
								bitcnt <= 4'h0;
								state <= 4'd7;
							end
						end
					end
					default: state <= 4'd0;
				endcase
		end
	assign mem_we = ((((state == 4'd5) && scl_rise) && (bitcnt == 4'h7)) && (reg_ptr > 8'h06)) && (reg_ptr <= 8'h5f);
	assign mem_wdata = {shift[6:0], sda};
	initial _sv2v_0 = 0;
endmodule
module x16_serial_card (
	clk,
	reset_n,
	cs,
	rwn,
	enable,
	addr,
	di,
	do_o,
	uart_rxd,
	uart_cts,
	uart_dsr,
	uart_ri,
	uart_txd,
	uart_rts,
	uart_dtr
);
	parameter integer CLK_HZ = 8000000;
	parameter [15:0] DEFAULT_DIVISOR = 16'd8;
	parameter integer TICK_K = 6826667;
	input wire clk;
	input wire reset_n;
	input wire cs;
	input wire rwn;
	input wire enable;
	input wire [2:0] addr;
	input wire [7:0] di;
	output reg [7:0] do_o;
	input wire uart_rxd;
	input wire uart_cts;
	input wire uart_dsr;
	input wire uart_ri;
	output wire uart_txd;
	output wire uart_rts;
	output wire uart_dtr;
	localparam integer FIFO_DEPTH = 16;
	reg [7:0] rx_fifo [0:FIFO_DEPTH - 1];
	reg [7:0] tx_fifo [0:FIFO_DEPTH - 1];
	reg [3:0] rx_wr_ptr;
	reg [3:0] rx_rd_ptr;
	reg [3:0] tx_wr_ptr;
	reg [3:0] tx_rd_ptr;
	reg [4:0] rx_count;
	reg [4:0] tx_count;
	reg [7:0] ier;
	reg [7:0] fcr;
	reg [7:0] lcr;
	reg [7:0] mcr;
	reg [7:0] scr;
	reg [15:0] divisor;
	reg lsr_overrun;
	reg lsr_parity;
	reg lsr_framing;
	reg lsr_break;
	reg [3:0] msr_delta;
	reg cts_prev;
	reg dsr_prev;
	reg ri_prev;
	reg dcd_prev;
	reg rx_meta;
	reg rx_sync;
	reg rx_prev;
	reg tx_busy;
	reg [23:0] tx_ticks;
	reg [3:0] tx_bits_left;
	reg [11:0] tx_shift;
	reg tx_line;
	reg rx_busy;
	reg [23:0] rx_ticks;
	reg [3:0] rx_sample_idx;
	reg [7:0] rx_shift;
	reg [3:0] rx_data_bits;
	reg [1:0] rx_stop_bits;
	reg rx_parity_en;
	reg rx_parity_even;
	reg rx_parity_stick;
	reg rx_calc_parity;
	wire dlab = lcr[7];
	wire fifo_en = fcr[0];
	wire loopback = mcr[4];
	wire [3:0] current_data_bits = 4'd5 + {2'b00, lcr[1:0]};
	wire [1:0] current_stop_bits = (lcr[2] && (lcr[1:0] == 2'b00) ? 2'd2 : (lcr[2] ? 2'd2 : 2'd1));
	wire current_parity_en = lcr[3];
	wire current_parity_even = lcr[4];
	wire current_parity_stick = lcr[5];
	wire [15:0] effective_divisor = (divisor == 16'd0 ? 16'd1 : divisor);
	reg [47:0] ticks_prod = 48'd0;
	reg [23:0] bit_ticks_now = 24'd1;
	always @(posedge clk) begin
		ticks_prod <= (effective_divisor * TICK_K) + 48'd32768;
		bit_ticks_now <= (ticks_prod[47:16] == 32'd0 ? 24'd1 : ticks_prod[39:16]);
	end
	wire cts_curr = (loopback ? mcr[1] : 1'b1);
	wire dsr_curr = (loopback ? mcr[0] : 1'b1);
	wire ri_curr = (loopback ? mcr[2] : uart_ri);
	wire dcd_curr = (loopback ? mcr[3] : 1'b1);
	wire [7:0] lsr_value = {1'b0, ~tx_busy && (tx_count == 5'd0), tx_count == 5'd0, lsr_break, lsr_framing, lsr_parity, lsr_overrun, rx_count != 5'd0};
	wire [7:0] msr_value = {dcd_curr, ri_curr, dsr_curr, cts_curr, msr_delta};
	wire [7:0] iir_value = (fifo_en ? 8'hc1 : 8'h01);
	assign uart_txd = (loopback ? 1'b1 : tx_line);
	assign uart_rts = (loopback ? 1'b1 : ~mcr[1]);
	assign uart_dtr = (loopback ? 1'b1 : ~mcr[0]);
	function parity_bit;
		input [7:0] data;
		input [3:0] bits;
		input even_parity;
		input stick_parity;
		reg raw;
		integer i;
		begin
			raw = 1'b0;
			for (i = 0; i < 8; i = i + 1)
				if (i < bits)
					raw = raw ^ data[i];
			if (stick_parity)
				parity_bit = ~even_parity;
			else if (even_parity)
				parity_bit = ~raw;
			else
				parity_bit = raw;
		end
	endfunction
	task push_rx;
		input [7:0] data;
		if (rx_count != FIFO_DEPTH) begin
			rx_fifo[rx_wr_ptr] <= data;
			rx_wr_ptr <= rx_wr_ptr + 4'd1;
			rx_count <= rx_count + 5'd1;
		end
		else
			lsr_overrun <= 1'b1;
	endtask
	task clear_rx_fifo;
		integer i;
		begin
			rx_wr_ptr <= 4'd0;
			rx_rd_ptr <= 4'd0;
			rx_count <= 5'd0;
			for (i = 0; i < FIFO_DEPTH; i = i + 1)
				rx_fifo[i] <= 8'h00;
		end
	endtask
	task clear_tx_fifo;
		integer i;
		begin
			tx_wr_ptr <= 4'd0;
			tx_rd_ptr <= 4'd0;
			tx_count <= 5'd0;
			for (i = 0; i < FIFO_DEPTH; i = i + 1)
				tx_fifo[i] <= 8'h00;
		end
	endtask
	always @(*) begin
		do_o = 8'hff;
		case (addr)
			3'd0: do_o = (dlab ? divisor[7:0] : (rx_count != 5'd0 ? rx_fifo[rx_rd_ptr] : 8'h00));
			3'd1: do_o = (dlab ? divisor[15:8] : ier);
			3'd2: do_o = iir_value;
			3'd3: do_o = lcr;
			3'd4: do_o = mcr;
			3'd5: do_o = lsr_value;
			3'd6: do_o = msr_value;
			3'd7: do_o = scr;
			default: do_o = 8'hff;
		endcase
	end
	always @(posedge clk or negedge reset_n) begin : sv2v_autoblock_1
		reg [7:0] tx_byte;
		reg [3:0] frame_bits;
		reg [11:0] frame_shift;
		reg parity_expected;
		if (!reset_n) begin
			rx_wr_ptr <= 4'd0;
			rx_rd_ptr <= 4'd0;
			tx_wr_ptr <= 4'd0;
			tx_rd_ptr <= 4'd0;
			rx_count <= 5'd0;
			tx_count <= 5'd0;
			ier <= 8'h00;
			fcr <= 8'h00;
			lcr <= 8'h00;
			mcr <= 8'h00;
			scr <= 8'h00;
			divisor <= DEFAULT_DIVISOR;
			lsr_overrun <= 1'b0;
			lsr_parity <= 1'b0;
			lsr_framing <= 1'b0;
			lsr_break <= 1'b0;
			msr_delta <= 4'h0;
			cts_prev <= 1'b1;
			dsr_prev <= 1'b1;
			ri_prev <= 1'b0;
			dcd_prev <= 1'b1;
			rx_meta <= 1'b1;
			rx_sync <= 1'b1;
			rx_prev <= 1'b1;
			tx_busy <= 1'b0;
			tx_ticks <= 24'd0;
			tx_bits_left <= 4'd0;
			tx_shift <= 12'hfff;
			tx_line <= 1'b1;
			rx_busy <= 1'b0;
			rx_ticks <= 24'd0;
			rx_sample_idx <= 4'd0;
			rx_shift <= 8'h00;
			rx_data_bits <= 4'd8;
			rx_stop_bits <= 2'd1;
			rx_parity_en <= 1'b0;
			rx_parity_even <= 1'b0;
			rx_parity_stick <= 1'b0;
			rx_calc_parity <= 1'b0;
		end
		else begin
			rx_meta <= uart_rxd;
			rx_sync <= rx_meta;
			rx_prev <= rx_sync;
			if (cts_curr != cts_prev) begin
				msr_delta[0] <= 1'b1;
				cts_prev <= cts_curr;
			end
			if (dsr_curr != dsr_prev) begin
				msr_delta[1] <= 1'b1;
				dsr_prev <= dsr_curr;
			end
			if (ri_prev && !ri_curr)
				msr_delta[2] <= 1'b1;
			ri_prev <= ri_curr;
			if (dcd_curr != dcd_prev) begin
				msr_delta[3] <= 1'b1;
				dcd_prev <= dcd_curr;
			end
			if ((cs && enable) && !rwn)
				case (addr)
					3'd0:
						if (dlab)
							divisor[7:0] <= di;
						else if (loopback)
							push_rx(di);
						else if (tx_count != FIFO_DEPTH) begin
							tx_fifo[tx_wr_ptr] <= di;
							tx_wr_ptr <= tx_wr_ptr + 4'd1;
							tx_count <= tx_count + 5'd1;
						end
					3'd1:
						if (dlab)
							divisor[15:8] <= di;
						else
							ier <= di;
					3'd2: begin
						fcr <= {2'b00, di[5:0]};
						if (di[1]) begin
							rx_wr_ptr <= 4'd0;
							rx_rd_ptr <= 4'd0;
							rx_count <= 5'd0;
						end
						if (di[2]) begin
							tx_wr_ptr <= 4'd0;
							tx_rd_ptr <= 4'd0;
							tx_count <= 5'd0;
						end
					end
					3'd3: lcr <= di;
					3'd4: mcr <= di;
					3'd7: scr <= di;
					default:
						;
				endcase
			if ((cs && enable) && rwn)
				case (addr)
					3'd0:
						if (!dlab && (rx_count != 5'd0)) begin
							rx_rd_ptr <= rx_rd_ptr + 4'd1;
							rx_count <= rx_count - 5'd1;
							lsr_overrun <= 1'b0;
							lsr_parity <= 1'b0;
							lsr_framing <= 1'b0;
							lsr_break <= 1'b0;
						end
					3'd5: begin
						lsr_overrun <= 1'b0;
						lsr_parity <= 1'b0;
						lsr_framing <= 1'b0;
						lsr_break <= 1'b0;
					end
					3'd6: msr_delta <= 4'h0;
					default:
						;
				endcase
			if (!tx_busy && (tx_count != 5'd0)) begin
				tx_byte = tx_fifo[tx_rd_ptr];
				frame_shift = 12'hfff;
				frame_shift[0] = 1'b0;
				frame_bits = (4'd1 + current_data_bits) + current_stop_bits;
				frame_shift[8:1] = tx_byte;
				if (current_parity_en) begin
					parity_expected = parity_bit(tx_byte, current_data_bits, current_parity_even, current_parity_stick);
					frame_shift[1 + current_data_bits] = parity_expected;
					frame_bits = frame_bits + 4'd1;
				end
				tx_shift <= frame_shift;
				tx_bits_left <= frame_bits;
				tx_ticks <= bit_ticks_now;
				tx_line <= 1'b0;
				tx_busy <= 1'b1;
				tx_rd_ptr <= tx_rd_ptr + 4'd1;
				tx_count <= tx_count - 5'd1;
			end
			else if (tx_busy) begin
				if (tx_ticks != 24'd0)
					tx_ticks <= tx_ticks - 24'd1;
				else begin
					tx_shift <= {1'b1, tx_shift[11:1]};
					tx_bits_left <= tx_bits_left - 4'd1;
					tx_ticks <= bit_ticks_now;
					tx_line <= tx_shift[1];
					if (tx_bits_left == 4'd1) begin
						tx_busy <= 1'b0;
						tx_line <= 1'b1;
					end
				end
			end
			if (!rx_busy) begin
				if (rx_prev && !rx_sync) begin
					rx_busy <= 1'b1;
					rx_ticks <= bit_ticks_now + (bit_ticks_now >> 1);
					rx_sample_idx <= 4'd0;
					rx_shift <= 8'h00;
					rx_data_bits <= current_data_bits;
					rx_stop_bits <= current_stop_bits;
					rx_parity_en <= current_parity_en;
					rx_parity_even <= current_parity_even;
					rx_parity_stick <= current_parity_stick;
					rx_calc_parity <= 1'b0;
				end
			end
			else if (rx_ticks != 24'd0)
				rx_ticks <= rx_ticks - 24'd1;
			else begin
				if (rx_sample_idx < rx_data_bits) begin
					rx_shift[rx_sample_idx] <= rx_sync;
					rx_calc_parity <= rx_calc_parity ^ rx_sync;
				end
				else if (rx_sample_idx < (rx_data_bits + rx_parity_en)) begin
					parity_expected = (rx_parity_stick ? ~rx_parity_even : (rx_parity_even ? ~rx_calc_parity : rx_calc_parity));
					if (rx_sync != parity_expected)
						lsr_parity <= 1'b1;
				end
				else if (!rx_sync)
					lsr_framing <= 1'b1;
				if (rx_sample_idx == (((rx_data_bits + rx_parity_en) + rx_stop_bits) - 4'd1)) begin
					if (rx_count != FIFO_DEPTH) begin
						rx_fifo[rx_wr_ptr] <= rx_shift;
						rx_wr_ptr <= rx_wr_ptr + 4'd1;
						rx_count <= rx_count + 5'd1;
					end
					else
						lsr_overrun <= 1'b1;
					rx_busy <= 1'b0;
				end
				else begin
					rx_sample_idx <= rx_sample_idx + 4'd1;
					rx_ticks <= bit_ticks_now;
				end
			end
		end
	end
endmodule
module ps2_to_smc_bridge (
	clk,
	reset_n,
	ps2_key,
	ps2_mouse,
	ps2_mouse_wheel,
	uart_byte,
	uart_byte_valid
);
	reg _sv2v_0;
	parameter signed [31:0] TPM_DELAY = 4000000;
	parameter signed [31:0] TPM_RATE = 736000;
	input wire clk;
	input wire reset_n;
	input wire [10:0] ps2_key;
	input wire [24:0] ps2_mouse;
	input wire [7:0] ps2_mouse_wheel;
	output reg [7:0] uart_byte;
	output reg uart_byte_valid;
	reg ev_ext;
	reg ev_pressed;
	reg [7:0] ev_code;
	function automatic [7:0] seq_byte;
		input reg [1:0] i;
		(* full_case, parallel_case *)
		case ({ev_ext, ev_pressed})
			2'b11: seq_byte = (i == 2'd0 ? 8'he0 : ev_code);
			2'b10: seq_byte = (i == 2'd0 ? 8'he0 : (i == 2'd1 ? 8'hf0 : ev_code));
			2'b01: seq_byte = ev_code;
			default: seq_byte = (i == 2'd0 ? 8'hf0 : ev_code);
		endcase
	endfunction
	reg [1:0] nbytes;
	always @(*) begin
		if (_sv2v_0)
			;
		(* full_case, parallel_case *)
		case ({ev_ext, ev_pressed})
			2'b01: nbytes = 2'd1;
			2'b10: nbytes = 2'd3;
			default: nbytes = 2'd2;
		endcase
	end
	localparam [1:0] S_IDLE = 2'd0;
	localparam [1:0] S_EMIT = 2'd1;
	localparam [1:0] S_MOUSE = 2'd2;
	reg [1:0] state;
	reg [2:0] idx;
	reg last_strobe;
	reg last_mstrobe;
	reg [9:0] key_fifo [0:7];
	reg [2:0] key_rd_ptr;
	reg [2:0] key_wr_ptr;
	reg [3:0] key_count;
	wire key_arrive = ps2_key[10] != last_strobe;
	wire key_push = key_arrive && (key_count != 4'd8);
	wire key_pop = (state == S_IDLE) && (key_count != 4'd0);
	reg tpm_valid;
	reg tpm_ext;
	reg [7:0] tpm_code;
	reg [31:0] tpm_cnt;
	reg [31:0] mev;
	wire signed [7:0] wz = $signed(ps2_mouse_wheel);
	wire [3:0] wheel_nib = (wz > 8'sd7 ? 4'h7 : (wz < -8'sd8 ? 4'h8 : wz[3:0]));
	function automatic [7:0] mseq_byte;
		input reg [2:0] i;
		case (i)
			3'd0: mseq_byte = 8'hff;
			3'd1: mseq_byte = mev[7:0];
			3'd2: mseq_byte = mev[15:8];
			3'd3: mseq_byte = mev[23:16];
			default: mseq_byte = mev[31:24];
		endcase
	endfunction
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			state <= S_IDLE;
			idx <= 2'd0;
			last_strobe <= 1'b0;
			last_mstrobe <= 1'b0;
			key_rd_ptr <= 3'd0;
			key_wr_ptr <= 3'd0;
			key_count <= 4'd0;
			ev_ext <= 1'b0;
			ev_pressed <= 1'b0;
			ev_code <= 8'h00;
			mev <= 32'h00000000;
			uart_byte <= 8'h00;
			uart_byte_valid <= 1'b0;
			tpm_valid <= 1'b0;
			tpm_ext <= 1'b0;
			tpm_code <= 8'h00;
			tpm_cnt <= 32'h00000000;
		end
		else begin
			uart_byte_valid <= 1'b0;
			if (key_arrive)
				last_strobe <= ps2_key[10];
			if (key_push) begin
				key_fifo[key_wr_ptr] <= ps2_key[9:0];
				key_wr_ptr <= key_wr_ptr + 3'd1;
			end
			if (key_pop)
				key_rd_ptr <= key_rd_ptr + 3'd1;
			case ({key_push, key_pop})
				2'b10: key_count <= key_count + 4'd1;
				2'b01: key_count <= key_count - 4'd1;
				default:
					;
			endcase
			if (tpm_valid && (tpm_cnt != 0))
				tpm_cnt <= tpm_cnt - 32'd1;
			case (state)
				S_IDLE:
					if (key_count != 0) begin
						ev_ext <= key_fifo[key_rd_ptr][8];
						ev_pressed <= key_fifo[key_rd_ptr][9];
						ev_code <= key_fifo[key_rd_ptr][7:0];
						idx <= 3'd0;
						state <= S_EMIT;
						if (key_fifo[key_rd_ptr][9]) begin
							tpm_valid <= ~(key_fifo[key_rd_ptr][8] & (key_fifo[key_rd_ptr][7:0] == 8'h77));
							tpm_ext <= key_fifo[key_rd_ptr][8];
							tpm_code <= key_fifo[key_rd_ptr][7:0];
							tpm_cnt <= TPM_DELAY;
						end
						else if ((key_fifo[key_rd_ptr][8] == tpm_ext) && (key_fifo[key_rd_ptr][7:0] == tpm_code))
							tpm_valid <= 1'b0;
					end
					else if (ps2_mouse[24] != last_mstrobe) begin
						last_mstrobe <= ps2_mouse[24];
						mev <= {4'h0, wheel_nib, ps2_mouse[23:0]};
						idx <= 3'd0;
						state <= S_MOUSE;
					end
					else if (tpm_valid && (tpm_cnt == 0)) begin
						ev_ext <= tpm_ext;
						ev_pressed <= 1'b1;
						ev_code <= tpm_code;
						idx <= 3'd0;
						state <= S_EMIT;
						tpm_cnt <= TPM_RATE;
					end
				S_EMIT: begin
					uart_byte <= seq_byte(idx[1:0]);
					uart_byte_valid <= 1'b1;
					if (idx[1:0] == (nbytes - 2'd1)) begin
						if ((ev_ext && (ev_code == 8'h77)) && ev_pressed) begin
							ev_pressed <= 1'b0;
							idx <= 3'd0;
						end
						else
							state <= S_IDLE;
					end
					else
						idx <= idx + 3'd1;
				end
				S_MOUSE: begin
					uart_byte <= mseq_byte(idx);
					uart_byte_valid <= 1'b1;
					if (idx == 3'd4)
						state <= S_IDLE;
					idx <= idx + 3'd1;
				end
				default: state <= S_IDLE;
			endcase
		end
	initial _sv2v_0 = 0;
endmodule
module snes_pad (
	clk,
	reset_n,
	joy,
	latch,
	jclk,
	data
);
	input wire clk;
	input wire reset_n;
	input wire [11:0] joy;
	input wire latch;
	input wire jclk;
	output wire data;
	wire [23:0] report = {~joy[5], ~joy[7], ~joy[10], ~joy[11], ~joy[3], ~joy[2], ~joy[1], ~joy[0], ~joy[4], ~joy[6], ~joy[8], ~joy[9], 12'b111100000000};
	reg [23:0] sr;
	reg jclk_d;
	always @(posedge clk or negedge reset_n)
		if (!reset_n) begin
			sr <= 24'hffffff;
			jclk_d <= 1'b1;
		end
		else begin
			jclk_d <= jclk;
			if (latch)
				sr <= report;
			else if (jclk & ~jclk_d)
				sr <= {sr[22:0], 1'b0};
		end
	assign data = sr[23];
endmodule
module wai_shim (
	sync,
	din_in,
	irq_n,
	nmi_n,
	rdy_in,
	din_out,
	rdy_out
);
	input wire sync;
	input wire [7:0] din_in;
	input wire irq_n;
	input wire nmi_n;
	input wire rdy_in;
	output wire [7:0] din_out;
	output wire rdy_out;
	wire fetch_wai = sync && (din_in == 8'hcb);
	wire fetch_stp = sync && (din_in == 8'hdb);
	wire stall = ((fetch_wai && irq_n) && nmi_n) | fetch_stp;
	assign rdy_out = rdy_in & ~stall;
	assign din_out = (fetch_wai || fetch_stp ? 8'hea : din_in);
endmodule
`default_nettype none
module x16_machine (
	clk_sys,
	reset,
	clk_vera,
	cpu_65c02,
	cart_all_ram,
	cart_bank,
	cart_bank_wr,
	mem_addr,
	mem_req,
	mem_we,
	mem_wdata,
	mem_rdata,
	mem_ready,
	cpu_phase,
	vram_addr,
	vram_wrdata,
	vram_wrnibblesel,
	vram_write,
	vram_rddata,
	vram_req,
	vram_busy,
	vga_r,
	vga_g,
	vga_b,
	vga_hs,
	vga_vs,
	vga_de,
	vera_audio_l,
	vera_audio_r,
	ym_audio_l,
	ym_audio_r,
	sd_img,
	spi_sck,
	spi_mosi,
	spi_miso,
	spi_cs_n,
	sdi_cs,
	sdi_tx_stb,
	sdi_tx_data,
	sdi_rx_data,
	ps2_key,
	ps2_mouse,
	ps2_wheel,
	joy1,
	joy2,
	rtc,
	nv_we,
	nv_addr,
	nv_wdata,
	nv_snoop_we,
	nv_snoop_addr,
	nv_snoop_data,
	nv_dirty_toggle,
	uart0_rxd,
	uart0_txd,
	uart0_cts,
	uart0_rts,
	uart1_rxd,
	uart1_txd,
	uart1_cts,
	uart1_rts,
	act_led,
	cpu_pc
);
	input wire clk_sys;
	input wire reset;
	input wire clk_vera;
	input wire cpu_65c02;
	input wire cart_all_ram;
	output wire [7:0] cart_bank;
	input wire cart_bank_wr;
	output reg [24:0] mem_addr;
	output reg mem_req;
	output reg mem_we;
	output reg [7:0] mem_wdata;
	input wire [7:0] mem_rdata;
	input wire mem_ready;
	output wire [3:0] cpu_phase;
	output wire [14:0] vram_addr;
	output wire [31:0] vram_wrdata;
	output wire [7:0] vram_wrnibblesel;
	output wire vram_write;
	input wire [31:0] vram_rddata;
	output wire vram_req;
	input wire vram_busy;
	output wire [3:0] vga_r;
	output wire [3:0] vga_g;
	output wire [3:0] vga_b;
	output wire vga_hs;
	output wire vga_vs;
	output wire vga_de;
	output wire [15:0] vera_audio_l;
	output wire [15:0] vera_audio_r;
	output reg [15:0] ym_audio_l;
	output reg [15:0] ym_audio_r;
	input wire sd_img;
	output wire spi_sck;
	output wire spi_mosi;
	input wire spi_miso;
	output wire spi_cs_n;
	output reg sdi_cs;
	output reg sdi_tx_stb;
	output reg [7:0] sdi_tx_data;
	input wire [7:0] sdi_rx_data;
	input wire [10:0] ps2_key;
	input wire [24:0] ps2_mouse;
	input wire [7:0] ps2_wheel;
	input wire [11:0] joy1;
	input wire [11:0] joy2;
	input wire [64:0] rtc;
	input wire nv_we;
	input wire [6:0] nv_addr;
	input wire [7:0] nv_wdata;
	output wire nv_snoop_we;
	output wire [6:0] nv_snoop_addr;
	output wire [7:0] nv_snoop_data;
	output wire nv_dirty_toggle;
	input wire uart0_rxd;
	output wire uart0_txd;
	input wire uart0_cts;
	output wire uart0_rts;
	input wire uart1_rxd;
	output wire uart1_txd;
	input wire uart1_cts;
	output wire uart1_rts;
	output wire [7:0] act_led;
	output wire [15:0] cpu_pc;
	reg [3:0] phase = 4'd0;
	always @(posedge clk_sys) phase <= (phase == 4'd11 ? 4'd0 : phase + 4'd1);
	wire cpu_ce = phase == 4'd11;
	assign cpu_phase = phase;
	wire phi2 = phase >= 4'd5;
	reg cycle_ok = 1'b1;
	always @(posedge clk_sys)
		if (phase == 4'd4)
			cycle_ok <= mem_ready;
	wire cpu_rdy = cycle_ok;
	wire cpu_en = cpu_ce & cpu_rdy;
	wire commit = cycle_ok & phi2;
	wire smc_reset_req;
	wire smc_nmi_req;
	wire smc_power_off_req;
	reg [11:0] smc_rst_stretch = 12'd0;
	always @(posedge clk_sys)
		if (smc_reset_req | smc_power_off_req)
			smc_rst_stretch <= 12'hfff;
		else if (smc_rst_stretch != 12'd0)
			smc_rst_stretch <= smc_rst_stretch - 12'd1;
	reg cpu02_sel = 1'b0;
	reg [7:0] cpusel_stretch = 8'd0;
	wire cpusel_reset_hold = cpusel_stretch != 8'd0;
	reg [1:0] cpu_rst_sync = 2'b00;
	wire sys_rst = (reset | (smc_rst_stretch != 12'd0)) | cpusel_reset_hold;
	always @(posedge clk_sys or posedge sys_rst)
		if (sys_rst)
			cpu_rst_sync <= 2'b00;
		else
			cpu_rst_sync <= {cpu_rst_sync[0], 1'b1};
	wire cpu_reset_n = cpu_rst_sync[1];
	always @(posedge clk_sys) begin
		if (cpu_65c02 != cpu02_sel)
			cpusel_stretch <= 8'd255;
		else if (cpusel_stretch != 8'd0)
			cpusel_stretch <= cpusel_stretch - 8'd1;
		if (!cpu_reset_n)
			cpu02_sel <= cpu_65c02;
	end
	wire [15:0] raw_a;
	wire [7:0] raw_do;
	wire raw_rwn;
	wire raw_vpb;
	wire raw_bus_valid;
	reg [15:0] cpu_a = 16'd0;
	reg [7:0] cpu_do = 8'd0;
	reg cpu_rwn = 1'b1;
	reg cpu_vpb = 1'b1;
	reg cpu_bus_valid = 1'b0;
	wire [7:0] cpu_di;
	wire cpu_sync;
	wire vera_irq_n;
	wire via1_irq_n;
	wire via2_irq_n;
	wire ym_irq_n;
	reg [1:0] vera_irq_sync = 2'b11;
	always @(posedge clk_sys) vera_irq_sync <= {vera_irq_sync[0], vera_irq_n};
	wire cpu_irq_n = ((vera_irq_sync[1] & via1_irq_n) & via2_irq_n) & ym_irq_n;
	reg [7:0] smc_nmi_stretch = 8'd0;
	always @(posedge clk_sys or negedge cpu_reset_n)
		if (!cpu_reset_n)
			smc_nmi_stretch <= 8'd0;
		else if (smc_nmi_req)
			smc_nmi_stretch <= 8'd200;
		else if (smc_nmi_stretch != 8'd0)
			smc_nmi_stretch <= smc_nmi_stretch - 8'd1;
	wire cpu_nmi_n = smc_nmi_stretch == 8'd0;
	wire [15:0] a816;
	wire [15:0] pc816;
	wire [7:0] do816;
	wire rwn816;
	wire sync816;
	wire vpb816;
	wire bv816;
	p65c816_wrap u_cpu816(
		.clk(clk_sys),
		.enable(cpu_en),
		.res_n(cpu_reset_n & ~cpu02_sel),
		.irq_n(cpu_irq_n),
		.nmi_n(cpu_nmi_n),
		.rdy(1'b1),
		.r_w_n(rwn816),
		.sync(sync816),
		.addr(a816),
		.din(cpu_di),
		.dout(do816),
		.pc(pc816),
		.emu_mode(),
		.i_flag(),
		.vpb(vpb816),
		.bus_valid(bv816)
	);
	wire [15:0] a02;
	wire [15:0] pc02;
	wire [7:0] do02;
	wire [7:0] di02_wai;
	wire rwn02;
	wire sync02;
	wire bv02;
	wire en02_wai;
	wai_shim u_wai02(
		.sync(sync02),
		.din_in(cpu_di),
		.irq_n(cpu_irq_n),
		.nmi_n(cpu_nmi_n),
		.rdy_in(cpu_en),
		.din_out(di02_wai),
		.rdy_out(en02_wai)
	);
	mj65c02_wrap u_cpu02(
		.clk(clk_sys),
		.enable(en02_wai),
		.res_n(cpu_reset_n & cpu02_sel),
		.irq_n(cpu_irq_n),
		.nmi_n(cpu_nmi_n),
		.rdy(1'b1),
		.r_w_n(rwn02),
		.sync(sync02),
		.addr(a02),
		.din(di02_wai),
		.dout(do02),
		.pc(pc02),
		.bus_valid(bv02)
	);
	assign raw_a = (cpu02_sel ? a02 : a816);
	assign raw_do = (cpu02_sel ? do02 : do816);
	assign raw_rwn = (cpu02_sel ? rwn02 : rwn816);
	assign cpu_sync = (cpu02_sel ? sync02 : sync816);
	assign cpu_pc = (cpu02_sel ? pc02 : pc816);
	assign raw_vpb = (cpu02_sel ? 1'b1 : vpb816);
	assign raw_bus_valid = (cpu02_sel ? bv02 : bv816);
	always @(posedge clk_sys)
		if (phase == 4'd1) begin
			cpu_a <= raw_a;
			cpu_do <= raw_do;
			cpu_rwn <= raw_rwn;
			cpu_vpb <= raw_vpb;
			cpu_bus_valid <= raw_bus_valid;
		end
	wire dec_valid = cpu_bus_valid | ~cpu_rwn;
	wire kernal_cs = dec_valid & (cpu_a[15:14] == 2'b11);
	wire vera_cs = dec_valid & (cpu_a[15:5] == 11'b10011111001);
	wire ym_cs = dec_valid & (cpu_a[15:4] == 12'h9f4);
	wire via1_cs = dec_valid & (cpu_a[15:4] == 12'h9f0);
	wire via2_cs = dec_valid & (cpu_a[15:4] == 12'h9f1);
	wire serial0_cs = dec_valid & (cpu_a[15:3] == 13'h13fc);
	wire serial1_cs = dec_valid & (cpu_a[15:3] == 13'h13fd);
	wire hi_ram_cs = dec_valid & (cpu_a[15:13] == 3'b101);
	wire lowram_cs = ((dec_valid & ~(cpu_a[15:14] == 2'b11)) & ~(cpu_a[15:8] == 8'h9f)) & ~(cpu_a[15:13] == 3'b101);
	wire acc_9f3e = cpu_bus_valid & (cpu_a == 16'h9f3e);
	wire acc_9f3f = cpu_bus_valid & (cpu_a == 16'h9f3f);
	wire sdi_acc = sd_img & (acc_9f3e | acc_9f3f);
	reg [7:0] rom_bank_r = 8'h00;
	reg [7:0] ram_bank_r = 8'h00;
	always @(posedge clk_sys or negedge cpu_reset_n)
		if (!cpu_reset_n) begin
			rom_bank_r <= 8'h00;
			ram_bank_r <= 8'h00;
		end
		else if (cpu_en) begin
			if (!cpu_vpb)
				rom_bank_r <= 8'h00;
			else if (lowram_cs && ~cpu_rwn) begin
				if (cpu_a == 16'h0001)
					rom_bank_r <= cpu_do;
				if (cpu_a == 16'h0000)
					ram_bank_r <= cpu_do;
			end
		end
	wire vector_fetch = (cpu02_sel ? ((cpu_rwn & (cpu_a[15:3] == 13'b1111111111111)) & (cpu_a[2:0] != 3'b000)) & (cpu_a[2:0] != 3'b001) : ~cpu_vpb);
	wire [7:0] eff_rom_bank = (vector_fetch ? 8'h00 : rom_bank_r);
	wire rom_open_sel = eff_rom_bank[7:4] == 4'h1;
	wire r_valid = raw_bus_valid | ~raw_rwn;
	wire r_kernal = r_valid & (raw_a[15:14] == 2'b11);
	wire r_hiram = r_valid & (raw_a[15:13] == 3'b101);
	wire r_lowram = ((r_valid & ~(raw_a[15:14] == 2'b11)) & ~(raw_a[15:8] == 8'h9f)) & ~(raw_a[15:13] == 3'b101);
	wire r_vector = (cpu02_sel ? ((raw_rwn & (raw_a[15:3] == 13'b1111111111111)) & (raw_a[2:0] != 3'b000)) & (raw_a[2:0] != 3'b001) : ~raw_vpb);
	wire [7:0] r_bank = (r_vector ? 8'h00 : rom_bank_r);
	wire mem_cs = (r_lowram | r_hiram) | (r_kernal & (r_bank[7:4] != 4'h1));
	wire mem_wr = ~raw_rwn & ((r_lowram | r_hiram) | ((r_kernal & |r_bank[7:5]) & (cart_all_ram | cart_bank_wr)));
	assign cart_bank = r_bank;
	always @(posedge clk_sys) begin
		mem_req <= 1'b0;
		if (phase == 4'd1) begin
			mem_req <= mem_cs & cpu_reset_n;
			mem_we <= mem_wr;
			mem_wdata <= raw_do;
			mem_addr <= (r_kernal ? {3'b001, r_bank, raw_a[13:0]} : (r_hiram ? {4'b0000, ram_bank_r, raw_a[12:0]} : {9'b010000000, raw_a}));
		end
	end
	reg [4:0] vera_rdaddr = 5'd0;
	reg [4:0] vera_wraddr = 5'd0;
	reg [7:0] vera_wrdata = 8'd0;
	reg vera_rd_stb = 1'b0;
	reg vera_wr_stb = 1'b0;
	reg [7:0] vera_rd_q = 8'd0;
	wire [7:0] vera_rddata;
	always @(posedge clk_sys) begin
		if (((phase == 4'd4) && mem_ready) && vera_cs) begin
			if (cpu_rwn) begin
				vera_rdaddr <= cpu_a[4:0];
				vera_rd_stb <= 1'b1;
			end
			else begin
				vera_wraddr <= cpu_a[4:0];
				vera_wrdata <= cpu_do;
				vera_wr_stb <= 1'b1;
			end
		end
		if (cpu_ce) begin
			vera_rd_stb <= 1'b0;
			vera_wr_stb <= 1'b0;
		end
		if (phase == 4'd8)
			vera_rd_q <= vera_rddata;
	end
	wire vera_lrck;
	wire vera_bck;
	wire vera_dat;
	wire vera_spi_sck;
	wire vera_spi_mosi;
	wire vera_spi_ssel_n;
	top u_vera(
		.clk25(clk_vera),
		.extbus_cs_n(~(vera_rd_stb | vera_wr_stb)),
		.extbus_rd_n(~vera_rd_stb),
		.extbus_wr_n(~vera_wr_stb),
		.extbus_rdaddr(vera_rdaddr),
		.extbus_wraddr(vera_wraddr),
		.extbus_wrdata(vera_wrdata),
		.extbus_rddata(vera_rddata),
		.extbus_irq_n(vera_irq_n),
		.vga_r(vga_r),
		.vga_g(vga_g),
		.vga_b(vga_b),
		.vga_hsync(vga_hs),
		.vga_vsync(vga_vs),
		.vga_de(vga_de),
		.vram_addr(vram_addr),
		.vram_wrdata(vram_wrdata),
		.vram_wrnibblesel(vram_wrnibblesel),
		.vram_write(vram_write),
		.vram_rddata_ext(vram_rddata),
		.vram_req(vram_req),
		.vram_busy(vram_busy),
		.spi_sck(vera_spi_sck),
		.spi_mosi(vera_spi_mosi),
		.spi_miso(spi_miso),
		.spi_ssel_n_sd(vera_spi_ssel_n),
		.audio_lrck(vera_lrck),
		.audio_bck(vera_bck),
		.audio_data(vera_dat),
		.audio_left(vera_audio_l),
		.audio_right(vera_audio_r)
	);
	assign spi_sck = vera_spi_sck;
	assign spi_mosi = vera_spi_mosi;
	assign spi_cs_n = vera_spi_ssel_n | sd_img;
	reg sdi_autotx = 1'b0;
	reg sdi_slow = 1'b0;
	always @(posedge clk_sys or negedge cpu_reset_n)
		if (!cpu_reset_n) begin
			sdi_cs <= 1'b0;
			sdi_autotx <= 1'b0;
			sdi_slow <= 1'b0;
			sdi_tx_stb <= 1'b0;
			sdi_tx_data <= 8'hff;
		end
		else begin
			sdi_tx_stb <= 1'b0;
			if (cpu_en && sdi_acc) begin
				if (~cpu_rwn) begin
					if (acc_9f3f) begin
						sdi_autotx <= cpu_do[2];
						sdi_slow <= cpu_do[1];
						sdi_cs <= cpu_do[0];
					end
					else begin
						sdi_tx_data <= cpu_do;
						sdi_tx_stb <= 1'b1;
					end
				end
				else if (acc_9f3e && sdi_autotx) begin
					sdi_tx_data <= 8'hff;
					sdi_tx_stb <= 1'b1;
				end
			end
		end
	wire [7:0] sdi_status = {5'b00000, sdi_autotx, sdi_slow, sdi_cs};
	reg [26:0] ym_nco = 27'd0;
	reg ym_pcen_n = 1'b1;
	always @(posedge clk_sys)
		if (ym_nco >= (27'd96000000 - 27'd3579545)) begin
			ym_nco <= ym_nco + (27'd3579545 - 27'd96000000);
			ym_pcen_n <= 1'b0;
		end
		else begin
			ym_nco <= ym_nco + 27'd3579545;
			ym_pcen_n <= 1'b1;
		end
	reg ym_bus_wr = 1'b0;
	reg ym_a0_r = 1'b0;
	reg [7:0] ym_d_r = 8'h00;
	reg [7:0] ym_status = 8'h00;
	reg [1:0] ym_post = 2'd0;
	reg [11:0] ym_tmo = 12'd0;
	wire [7:0] ym_od;
	wire ym_pending = ym_post != 2'd0;
	always @(posedge clk_sys or negedge cpu_reset_n)
		if (!cpu_reset_n) begin
			ym_post <= 2'd0;
			ym_bus_wr <= 1'b0;
		end
		else
			case (ym_post)
				2'd0: begin
					ym_status <= ym_od;
					if ((cpu_en && ym_cs) && ~cpu_rwn) begin
						ym_a0_r <= cpu_a[0];
						ym_d_r <= cpu_do;
						ym_bus_wr <= 1'b1;
						ym_tmo <= 12'd64;
						ym_post <= 2'd1;
					end
				end
				2'd1:
					if (ym_tmo != 12'd0)
						ym_tmo <= ym_tmo - 12'd1;
					else begin
						ym_bus_wr <= 1'b0;
						if (ym_a0_r) begin
							ym_post <= 2'd2;
							ym_tmo <= 12'd768;
						end
						else
							ym_post <= 2'd0;
					end
				2'd2: begin
					ym_tmo <= ym_tmo - 12'd1;
					if (ym_od[7]) begin
						ym_post <= 2'd3;
						ym_tmo <= 12'd1920;
					end
					else if (ym_tmo == 12'd0)
						ym_post <= 2'd0;
				end
				2'd3: begin
					ym_tmo <= ym_tmo - 12'd1;
					if (!ym_od[7] || (ym_tmo == 12'd0))
						ym_post <= 2'd0;
				end
			endcase
	wire [7:0] ym_rd_data = {ym_status[7] | ym_pending, ym_status[6:0]};
	wire [15:0] ym_emu_l;
	wire [15:0] ym_emu_r;
	IKAOPM #(
		.FULLY_SYNCHRONOUS(1),
		.FAST_RESET(1),
		.USE_BRAM(0)
	) u_ym2151(
		.i_EMUCLK(clk_sys),
		.i_phiM_PCEN_n(ym_pcen_n),
		.i_IC_n(cpu_reset_n),
		.i_CS_n(1'b0),
		.i_RD_n(ym_bus_wr),
		.i_WR_n(~ym_bus_wr),
		.i_A0((ym_bus_wr ? ym_a0_r : 1'b0)),
		.i_D(ym_d_r),
		.o_D(ym_od),
		.o_D_OE(),
		.o_CT1(),
		.o_CT2(),
		.o_IRQ_n(ym_irq_n),
		.o_SH1(),
		.o_SH2(),
		.o_SO(),
		.o_EMU_R(ym_emu_r),
		.o_EMU_L(ym_emu_l),
		.o_EMU_R_SAMPLE(),
		.o_EMU_L_SAMPLE()
	);
	always @(posedge clk_sys) begin
		ym_audio_l <= ym_emu_l;
		ym_audio_r <= ym_emu_r;
	end
	wire [7:0] via1_data;
	wire [7:0] via1_pa_in;
	wire [7:0] via1_pa_out;
	wire [7:0] via1_pa_oe;
	wire [7:0] via1_pb_in;
	wire [7:0] via1_pb_out;
	wire [7:0] via1_pb_oe;
	wire smc_sda_drv_low;
	wire rtc_sda_drv_low;
	wire via_sda_drv_low = via1_pa_oe[0] & ~via1_pa_out[0];
	wire via_scl_drv_low = via1_pa_oe[1] & ~via1_pa_out[1];
	wire bus_sda = ~((via_sda_drv_low | smc_sda_drv_low) | rtc_sda_drv_low);
	wire bus_scl = ~via_scl_drv_low;
	rtc_x16 #(.CLK_HZ(96000000)) u_rtc(
		.clk(clk_sys),
		.reset_n(cpu_reset_n),
		.sda_bus(bus_sda),
		.scl_bus(bus_scl),
		.sda_drive_low(rtc_sda_drv_low),
		.hps_rtc(rtc),
		.nv_we(nv_we),
		.nv_addr(nv_addr),
		.nv_wdata(nv_wdata),
		.nv_snoop_we(nv_snoop_we),
		.nv_snoop_addr(nv_snoop_addr),
		.nv_snoop_data(nv_snoop_data),
		.nv_dirty_toggle(nv_dirty_toggle)
	);
	wire snes_latch = via1_pa_out[2] | ~via1_pa_oe[2];
	wire snes_clk = via1_pa_out[3] | ~via1_pa_oe[3];
	wire snes_data1;
	wire snes_data2;
	snes_pad u_pad1(
		.clk(clk_sys),
		.reset_n(cpu_reset_n),
		.joy(joy1),
		.latch(snes_latch),
		.jclk(snes_clk),
		.data(snes_data1)
	);
	snes_pad u_pad2(
		.clk(clk_sys),
		.reset_n(cpu_reset_n),
		.joy(joy2),
		.latch(snes_latch),
		.jclk(snes_clk),
		.data(snes_data2)
	);
	assign via1_pa_in[0] = bus_sda;
	assign via1_pa_in[1] = bus_scl;
	assign via1_pa_in[3:2] = via1_pa_out[3:2] | ~via1_pa_oe[3:2];
	assign via1_pa_in[4] = 1'b1;
	assign via1_pa_in[5] = 1'b1;
	assign via1_pa_in[6] = snes_data2;
	assign via1_pa_in[7] = snes_data1;
	assign via1_pb_in[7:6] = 2'b11;
	assign via1_pb_in[5:0] = via1_pb_out[5:0] | ~via1_pb_oe[5:0];
	via65c22 u_via1(
		.clk(clk_sys),
		.reset_n(cpu_reset_n),
		.cs(via1_cs & commit),
		.rwn(cpu_rwn),
		.enable(cpu_en),
		.ce(cpu_ce),
		.addr(cpu_a[3:0]),
		.di(cpu_do),
		.do_o(via1_data),
		.pa_in(via1_pa_in),
		.pa_out(via1_pa_out),
		.pa_oe(via1_pa_oe),
		.pb_in(via1_pb_in),
		.pb_out(via1_pb_out),
		.pb_oe(via1_pb_oe),
		.ca1_in(1'b0),
		.ca2_in(1'b0),
		.cb1_in(1'b0),
		.cb2_in(1'b0),
		.irq_n(via1_irq_n)
	);
	wire [7:0] via2_data;
	wire [7:0] via2_pa_out;
	wire [7:0] via2_pa_oe;
	wire [7:0] via2_pb_out;
	wire [7:0] via2_pb_oe;
	via65c22 u_via2(
		.clk(clk_sys),
		.reset_n(cpu_reset_n),
		.cs(via2_cs & commit),
		.rwn(cpu_rwn),
		.enable(cpu_en),
		.ce(cpu_ce),
		.addr(cpu_a[3:0]),
		.di(cpu_do),
		.do_o(via2_data),
		.pa_in(via2_pa_out | ~via2_pa_oe),
		.pa_out(via2_pa_out),
		.pa_oe(via2_pa_oe),
		.pb_in(via2_pb_out | ~via2_pb_oe),
		.pb_out(via2_pb_out),
		.pb_oe(via2_pb_oe),
		.ca1_in(1'b0),
		.ca2_in(1'b0),
		.cb1_in(1'b0),
		.cb2_in(1'b0),
		.irq_n(via2_irq_n)
	);
	wire [7:0] serial0_data;
	wire [7:0] serial1_data;
	x16_serial_card #(
		.CLK_HZ(96000000),
		.DEFAULT_DIVISOR(16'd8),
		.TICK_K(6826667)
	) u_serial0(
		.clk(clk_sys),
		.reset_n(cpu_reset_n),
		.cs(serial0_cs),
		.rwn(cpu_rwn),
		.enable(cpu_en),
		.addr(cpu_a[2:0]),
		.di(cpu_do),
		.do_o(serial0_data),
		.uart_rxd(uart0_rxd),
		.uart_cts(uart0_cts),
		.uart_dsr(1'b0),
		.uart_ri(1'b0),
		.uart_txd(uart0_txd),
		.uart_rts(uart0_rts),
		.uart_dtr()
	);
	x16_serial_card #(
		.CLK_HZ(96000000),
		.DEFAULT_DIVISOR(16'd32),
		.TICK_K(6291456)
	) u_serial1(
		.clk(clk_sys),
		.reset_n(cpu_reset_n),
		.cs(serial1_cs),
		.rwn(cpu_rwn),
		.enable(cpu_en),
		.addr(cpu_a[2:0]),
		.di(cpu_do),
		.do_o(serial1_data),
		.uart_rxd(uart1_rxd),
		.uart_cts(uart1_cts),
		.uart_dsr(1'b0),
		.uart_ri(1'b0),
		.uart_txd(uart1_txd),
		.uart_rts(uart1_rts),
		.uart_dtr()
	);
	wire [7:0] smc_uart_byte;
	wire smc_uart_byte_valid;
	ps2_to_smc_bridge #(
		.TPM_DELAY(48000000),
		.TPM_RATE(8832000)
	) u_ps2_bridge(
		.clk(clk_sys),
		.reset_n(cpu_reset_n),
		.ps2_key(ps2_key),
		.ps2_mouse(ps2_mouse),
		.ps2_mouse_wheel(ps2_wheel),
		.uart_byte(smc_uart_byte),
		.uart_byte_valid(smc_uart_byte_valid)
	);
	smc_x16 u_smc(
		.clk(clk_sys),
		.reset_n(cpu_reset_n),
		.sda_bus(bus_sda),
		.scl_bus(bus_scl),
		.sda_drive_low(smc_sda_drv_low),
		.uart_byte(smc_uart_byte),
		.uart_byte_valid(smc_uart_byte_valid),
		.power_off_req(smc_power_off_req),
		.reset_req(smc_reset_req),
		.nmi_req(smc_nmi_req),
		.act_led_r(act_led),
		.dbg_kbd_count(),
		.dbg_saw_start(),
		.dbg_saw_addr_match(),
		.dbg_saw_byte(),
		.dbg_saw_repeat(),
		.dbg_saw_stop(),
		.dbg_saw_tx(),
		.dbg_last_cmd(),
		.dbg_last_addr_byte(),
		.dbg_kbd_pop(),
		.dbg_tx_byte()
	);
	reg [7:0] open_bus_r = 8'h00;
	always @(posedge clk_sys)
		if (cpu_en)
			open_bus_r <= (cpu_rwn ? cpu_di : cpu_do);
	assign cpu_di = (kernal_cs ? (rom_open_sel ? 8'hff : mem_rdata) : (hi_ram_cs ? mem_rdata : (sdi_acc & acc_9f3e ? sdi_rx_data : (sdi_acc & acc_9f3f ? sdi_status : (vera_cs ? vera_rd_q : (ym_cs ? ym_rd_data : (via1_cs ? via1_data : (via2_cs ? via2_data : (serial0_cs ? serial0_data : (serial1_cs ? serial1_data : (lowram_cs ? mem_rdata : open_bus_r)))))))))));
endmodule
`default_nettype wire