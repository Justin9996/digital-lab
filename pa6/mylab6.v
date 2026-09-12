`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/06 15:06:39
// Design Name: 
// Module Name: mylab6
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

// 顶层模块
module keyboard_top(
    input  wire       clk,      
    input  wire       clrn,     
    input  wire       ps2_clk,   
    input  wire       ps2_data, 
    output wire [7:0] an,       
    output wire [6:0] seg,       
    output wire [1:0] led     
);

    //  内部连线
    wire [7:0] ps2_byte;
    wire       ps2_ready;
    wire       ps2_nextdata_n;
    wire       ev_valid, ev_make, ev_ext;
    wire [7:0] ev_code;
    wire [7:0] cur_key, ascii_key, key_count;
    wire       shift_led, ctrl_led;

    //PS/2 接口模块：采样并缓存字节
    ps2_keyboard ps2_if (
        .clk(clk), .clrn(clrn),
        .ps2_clk(ps2_clk), .ps2_data(ps2_data),
        .data(ps2_byte), .ready(ps2_ready),
        .nextdata_n(ps2_nextdata_n), .overflow()
    );

    // PS/2 字节解析：转为事件流
    ps2_event parser (
        .clk(clk), .rstn(clrn),
        .byte_in(ps2_byte), .byte_ready(ps2_ready),
        .nextdata_n(ps2_nextdata_n),
        .ev_valid(ev_valid), .ev_make(ev_make),
        .ev_ext(ev_ext), .ev_code(ev_code)
    );

    // 键盘核心逻辑：状态管理与 ASCII 映射 
    keyboard_core core (
        .clk(clk), .rstn(clrn),
        .ev_valid(ev_valid), .ev_make(ev_make),
        .ev_ext(ev_ext), .ev_code(ev_code),
        .cur_key(cur_key), .ascii_key(ascii_key),
        .key_count(key_count),
        .shift_led(shift_led), .ctrl_led(ctrl_led)
    );

    // 数码管显示模块
    seg_display_8digit segs (
        .clk(clk), .rstn(clrn),
        .count(key_count), .ascii(ascii_key), .scancode(cur_key),
        .an(an), .seg(seg)
    );

    //  LED 指示 
    assign led = {shift_led, ctrl_led};

endmodule


// PS/2 接收模块
module ps2_keyboard(
    input  wire clk,
    input  wire clrn,
    input  wire ps2_clk,
    input  wire ps2_data,
    output wire [7:0] data,
    output reg  ready,
    input  wire nextdata_n,   // 低电平时读出下一个字节
    output reg  overflow
);
    reg [10:0] buffer;
    reg [3:0]  count;          
    reg [2:0]  ps2_clk_sync;

    reg [7:0] data_reg;
    reg       data_ready;

    always @(posedge clk) ps2_clk_sync <= {ps2_clk_sync[1:0], ps2_clk};
    wire sampling = ~ps2_clk_sync[2] & ps2_clk_sync[1]; // 下降沿检测

    always @(posedge clk) begin
        if (!clrn) begin
            count      <= 4'd0;
            buffer     <= 11'd0;
            data_reg   <= 8'h00;
            data_ready <= 1'b0;
            ready      <= 1'b0;
            overflow   <= 1'b0;
        end else begin
            if (sampling) begin
                buffer[count] <= ps2_data;
                if (count == 4'd10) begin
                    if ((buffer[0] == 1'b0) && (buffer[10] == 1'b1) && (^buffer[9:1] == 1'b1)) begin
                        data_reg   <= buffer[8:1];
                        data_ready <= 1'b1;
                        ready      <= 1'b1;
                    end
                    count <= 4'd0;
                end else begin
                    count <= count + 4'd1;
                end
            end

            if (data_ready && nextdata_n == 1'b0) begin
                data_ready <= 1'b0;
                ready      <= 1'b0;
            end

            overflow <= 1'b0;
        end
    end

    assign data = data_reg;

endmodule


//  事件解析模块
// 功能：处理 F0 前缀，生成按下/释放事件。
module ps2_event(
    input  wire clk,
    input  wire rstn,
    input  wire [7:0] byte_in,
    input  wire byte_ready,
    output reg  nextdata_n,
    output reg  ev_valid,
    output reg  ev_make,
    output reg  ev_ext,
    output reg [7:0] ev_code
);
    reg pending_ext, pending_break, wait_pop;

    always @(posedge clk) begin
        if (!rstn) begin
            pending_ext <= 0; pending_break <= 0;
            wait_pop <= 0; nextdata_n <= 1;
            ev_valid <= 0; ev_make <= 0; ev_ext <= 0; ev_code <= 0;
        end else begin
            ev_valid <= 0;
            if (!wait_pop) begin
                if (byte_ready) begin
                    nextdata_n <= 0; wait_pop <= 1; // 请求取数
                end else nextdata_n <= 1;
            end else begin
                nextdata_n <= 1; wait_pop <= 0;
                if (byte_in == 8'hE0) pending_ext <= 1;
                else if (byte_in == 8'hF0) pending_break <= 1;
                else begin
                    ev_valid <= 1;
                    ev_make  <= ~pending_break;
                    ev_ext   <= pending_ext;
                    ev_code  <= byte_in;
                    pending_ext <= 0; pending_break <= 0;
                end
            end
        end
    end
endmodule


// Shift/Ctrl 指示与 Shift 改变 ASCII 显示（大小写）
module keyboard_core(
    input  wire       clk,
    input  wire       rstn,
    input  wire       ev_valid,
    input  wire       ev_make,
    input  wire       ev_ext,
    input  wire [7:0] ev_code,
    output reg  [7:0] cur_key,
    output reg  [7:0] ascii_key,
    output reg  [7:0] key_count,
    output reg        shift_led,
    output reg        ctrl_led
);
    localparam LSHIFT = 8'h12, RSHIFT = 8'h59, LCTRL = 8'h14;

    // 映射表
    reg [7:0] ascii_tab [0:255];
    integer i;
    initial begin
        for (i=0;i<256;i=i+1) ascii_tab[i] = 8'h00;
        ascii_tab[8'h1C]="a"; ascii_tab[8'h32]="b"; ascii_tab[8'h21]="c";
        ascii_tab[8'h23]="d"; ascii_tab[8'h24]="e"; ascii_tab[8'h2B]="f";
        ascii_tab[8'h34]="g"; ascii_tab[8'h33]="h"; ascii_tab[8'h43]="i";
        ascii_tab[8'h3B]="j"; ascii_tab[8'h42]="k"; ascii_tab[8'h4B]="l";
        ascii_tab[8'h3A]="m"; ascii_tab[8'h31]="n"; ascii_tab[8'h44]="o";
        ascii_tab[8'h4D]="p"; ascii_tab[8'h15]="q"; ascii_tab[8'h2D]="r";
        ascii_tab[8'h1B]="s"; ascii_tab[8'h2C]="t"; ascii_tab[8'h3C]="u";
        ascii_tab[8'h2A]="v"; ascii_tab[8'h1D]="w"; ascii_tab[8'h22]="x";
        ascii_tab[8'h35]="y"; ascii_tab[8'h1A]="z";
        ascii_tab[8'h45]="0"; ascii_tab[8'h16]="1"; ascii_tab[8'h1E]="2";
        ascii_tab[8'h26]="3"; ascii_tab[8'h25]="4"; ascii_tab[8'h2E]="5";
        ascii_tab[8'h36]="6"; ascii_tab[8'h3D]="7"; ascii_tab[8'h3E]="8";
        ascii_tab[8'h46]="9"; ascii_tab[8'h29]=8'h20; // 空格
    end

    // 内部状态
    reg shift_down;
    reg ctrl_down;

    reg key_down;          
    reg [7:0] held_code;  

    // 用于检测 ev_valid 的上升沿
    reg ev_valid_d;
    wire ev_valid_posedge = ev_valid & ~ev_valid_d;
    
    reg next_shift;
    reg next_ctrl;

    // 同步 ev_valid 
    always @(posedge clk) begin
        if (!rstn) ev_valid_d <= 1'b0;
        else ev_valid_d <= ev_valid;
    end

    always @(posedge clk) begin
        if (!rstn) begin
            cur_key    <= 8'h00;
            ascii_key  <= 8'h00;
            key_count  <= 8'h00;
            shift_down <= 1'b0;
            ctrl_down  <= 1'b0;
            shift_led  <= 1'b0;
            ctrl_led   <= 1'b0;
            key_down   <= 1'b0;
            held_code  <= 8'h00;
        end else begin
            shift_led <= shift_down;
            ctrl_led  <= ctrl_down;

            if (ev_valid_posedge) begin
                next_shift = shift_down;
                next_ctrl  = ctrl_down;

                if ((ev_code == LSHIFT || ev_code == RSHIFT) && !ev_ext) begin
                    next_shift = ev_make;
                end
                if ((ev_code == LCTRL) ) begin
                    next_ctrl = ev_make;
                end

                shift_down <= next_shift;
                ctrl_down  <= next_ctrl;

                if (( (ev_code==LSHIFT || ev_code==RSHIFT || ev_code==LCTRL) )) begin
                    if (key_down && ascii_tab[held_code] != 8'h00) begin
                        if ((ascii_tab[held_code] >= "a") && (ascii_tab[held_code] <= "z") && next_shift)
                            ascii_key <= ascii_tab[held_code] - 8'h20; // 大写
                        else
                            ascii_key <= ascii_tab[held_code];
                    end
                end else begin
                    if (ev_make) begin
                        if (!key_down) begin
                            if (ascii_tab[ev_code] != 8'h00) begin
                                key_down   <= 1'b1;
                                held_code  <= ev_code;
                                cur_key    <= ev_code;
                                if ((ascii_tab[ev_code] >= "a") && (ascii_tab[ev_code] <= "z") && next_shift)
                                    ascii_key <= ascii_tab[ev_code] - 8'h20;
                                else
                                    ascii_key <= ascii_tab[ev_code];
                                key_count <= key_count + 8'h01;
                            end else begin
                            end
                        end else begin
                        end
                    end else begin
                        if (key_down && (ev_code == held_code)) begin
                            key_down  <= 1'b0;
                            held_code <= 8'h00;
                            cur_key   <= 8'h00;
                            ascii_key <= 8'h00;
                        end
                    end
                end
            end
        end
    end
endmodule


//数码管显示模块
// 功能：循环扫描显示按键次数、ASCII、扫描码。
module seg_display_8digit(
    input  wire clk,
    input  wire rstn,
    input  wire [7:0] count,
    input  wire [7:0] ascii,
    input  wire [7:0] scancode,
    output reg  [7:0] an,
    output reg  [6:0] seg
);
    reg [2:0] scan_sel;
    reg [19:0] clkdiv;
    reg [3:0] cur_nibble;
    reg       cur_active;

    wire [3:0] cnt_hi = count[7:4];
    wire [3:0] cnt_lo = count[3:0];
    wire [3:0] asc_hi = ascii[7:4];
    wire [3:0] asc_lo = ascii[3:0];
    wire [3:0] scn_hi = scancode[7:4];
    wire [3:0] scn_lo = scancode[3:0];

    // 时钟分频
    always @(posedge clk)
        if (!rstn) clkdiv <= 0;
        else clkdiv <= clkdiv + 1;

    // 动态扫描控制
    always @(posedge clkdiv[16])
        if (!rstn) scan_sel <= 0;
        else scan_sel <= scan_sel + 1;

    // 位选与显示内容控制
    always @(*) begin
        an = 8'b11111111; cur_nibble = 0; cur_active = 0;
        case (scan_sel)
            3'd7: begin an=8'b01111111; cur_nibble=cnt_hi; cur_active=1; end
            3'd6: begin an=8'b10111111; cur_nibble=cnt_lo; cur_active=1; end
            3'd4: if(scancode!=0) begin an=8'b11111101; cur_nibble=scn_hi; cur_active=1; end
            3'd3: if(scancode!=0) begin an=8'b11111110; cur_nibble=scn_lo; cur_active=1; end
            3'd1: if(ascii!=0)    begin an=8'b11101111; cur_nibble=asc_hi; cur_active=1; end
            3'd0: if(ascii!=0)    begin an=8'b11110111; cur_nibble=asc_lo; cur_active=1; end
        endcase
    end

    // 十六进制转七段码
    always @(*) begin
        if (!cur_active) seg = 7'b1111111;
        else case (cur_nibble)
            4'h0: seg=7'b1000000; 4'h1: seg=7'b1111001;
            4'h2: seg=7'b0100100; 4'h3: seg=7'b0110000;
            4'h4: seg=7'b0011001; 4'h5: seg=7'b0010010;
            4'h6: seg=7'b0000010; 4'h7: seg=7'b1111000;
            4'h8: seg=7'b0000000; 4'h9: seg=7'b0010000;
            4'hA: seg=7'b0001000; 4'hB: seg=7'b0000011;
            4'hC: seg=7'b1000110; 4'hD: seg=7'b0100001;
            4'hE: seg=7'b0000110; 4'hF: seg=7'b0001110;
            default: seg=7'b1111111;
        endcase
    end
endmodule

