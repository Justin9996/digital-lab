module kb_vga_terminal_top(
    input  wire clk,      
    input  wire clrn,      // 低有效复位
    input  wire ps2_clk,
    input  wire ps2_data,
    output wire hsync,
    output wire vsync,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b
);
    //1. 生成 VGA 像素时钟 25MHz
    reg [1:0] clk_div;
    reg       pclk_reg;

    always @(posedge clk or negedge clrn) begin
        if (!clrn) begin
            clk_div  <= 2'b0;
            pclk_reg <= 1'b0;
        end else begin
            clk_div  <= clk_div + 2'b1;
            pclk_reg <= clk_div[1];   // 100MHz / 4 = 25MHz
        end
    end

    wire pclk = pclk_reg;

    //2. PS/2 接收 & 解析
    wire [7:0] ps2_byte;
    wire       ps2_ready;
    wire       ps2_nextdata_n;

    ps2_keyboard u_ps2 (
        .clk(clk),
        .clrn(clrn),
        .ps2_clk(ps2_clk),
        .ps2_data(ps2_data),
        .data(ps2_byte),
        .ready(ps2_ready),
        .nextdata_n(ps2_nextdata_n),
        .overflow()
    );

    wire       ev_valid;
    wire       ev_make;
    wire       ev_ext;
    wire [7:0] ev_code;

    ps2_event u_ev (
        .clk(clk),
        .rstn(clrn),          // 低有效
        .byte_in(ps2_byte),
        .byte_ready(ps2_ready),
        .nextdata_n(ps2_nextdata_n),
        .ev_valid(ev_valid),
        .ev_make(ev_make),
        .ev_ext(ev_ext),
        .ev_code(ev_code)
    );

    //3. 扫描码 -> 终端事件
    wire       ch_valid;
    wire [7:0] ch_ascii;
    wire       enter_pulse;
    wire       backspace_pulse;
    wire       arrow_up;
    wire       arrow_down;
    wire       arrow_left;
    wire       arrow_right;

    ps2_terminal_core u_kbd_term (
        .clk(clk),
        .rstn(clrn),
        .ev_valid(ev_valid),
        .ev_make(ev_make),
        .ev_ext(ev_ext),
        .ev_code(ev_code),
        .char_valid(ch_valid),
        .char_ascii(ch_ascii),
        .enter(enter_pulse),
        .backspace(backspace_pulse),
        .arrow_up(arrow_up),
        .arrow_down(arrow_down),
        .arrow_left(arrow_left),
        .arrow_right(arrow_right)
    );

    //4. 终端缓冲 & 光标控制
    // 逻辑上是 30x70 的字符阵列
    wire [4:0] term_row;    // 0..29
    wire [6:0] term_col;    // 0..69
    wire [7:0] term_char;

    wire [4:0] cursor_row;
    wire [6:0] cursor_col;
    wire       cursor_vis;

    text_terminal u_term (
        .clk(clk),
        .rstn(clrn),
        .char_valid(ch_valid),
        .char_ascii(ch_ascii),
        .enter(enter_pulse),
        .backspace(backspace_pulse),
        .arrow_up(arrow_up),
        .arrow_down(arrow_down),
        .arrow_left(arrow_left),
        .arrow_right(arrow_right),

        .rd_row(term_row),
        .rd_col(term_col),
        .rd_char(term_char),

        .cursor_row(cursor_row),
        .cursor_col(cursor_col),
        .cursor_vis(cursor_vis)
    );

    //5. VGA 时序
    wire [9:0] h_addr;
    wire [9:0] v_addr;
    wire [11:0] vga_data;
    wire        vga_valid;

    vga_ctrl u_vga (
        .pclk(pclk),
        .reset(~clrn),       // vga_ctrl 是高有效 reset
        .vga_data(vga_data),
        .h_addr(h_addr),
        .v_addr(v_addr),
        .hsync(hsync),
        .vsync(vsync),
        .valid(vga_valid),
        .vga_r(vga_r),
        .vga_g(vga_g),
        .vga_b(vga_b)
    );

    //6. 像素坐标 -> 字符坐标
    // 640x480，字符单元 9x16 像素 => 70x30 字符
    // 只在前 630 像素（70*9）区域显示字符，右边 10 像素留空

    wire [3:0] row_in_char;   // 字符内部行号 0..15
    wire [3:0] col_in_char;   // 字符内部列号 0..8
    wire       char_area;     // 是否在 70 列字符区域内

    assign char_area   = (h_addr < 10'd630); 
    assign term_col    = char_area ? (h_addr / 10'd9)  : 7'd0; 
    assign term_row    =            (v_addr / 10'd16);  
    assign row_in_char = v_addr[3:0];                          // v_addr % 16
    assign col_in_char = char_area ? (h_addr % 10'd9) : 4'd0;   // 0..8

    //7. 字库：ASCII + 行号 -> 9bit 点阵
    wire [8:0] font_bits;   // bits[0] 是最左边像素，bits[8] 最右边

    font_rom u_font (
        .char_code(term_char),
        .row(row_in_char),
        .bits(font_bits)
    );

    // 当前像素是否是“字的笔画”
    wire pixel_on = char_area && font_bits[col_in_char];

    // 字符颜色：白字黑底
    assign vga_data = (vga_valid && pixel_on) ? 12'hfff : 12'h000;

endmodule


module ps2_terminal_core(
    input  wire       clk,
    input  wire       rstn,      // 低有效

    input  wire       ev_valid,
    input  wire       ev_make,
    input  wire       ev_ext,
    input  wire [7:0] ev_code,

    output reg        char_valid,
    output reg [7:0]  char_ascii,
    output reg        enter,
    output reg        backspace,
    output reg        arrow_up,
    output reg        arrow_down,
    output reg        arrow_left,
    output reg        arrow_right
);
    localparam LSHIFT = 8'h12;
    localparam RSHIFT = 8'h59;
    localparam LCTRL  = 8'h14;

    // 扫描码 -> ASCII
    reg [7:0] ascii_tab [0:255];
    integer i;
    initial begin
        for (i = 0; i < 256; i = i + 1)
            ascii_tab[i] = 8'h00;

        // 字母
        ascii_tab[8'h1C] = "a"; ascii_tab[8'h32] = "b"; ascii_tab[8'h21] = "c";
        ascii_tab[8'h23] = "d"; ascii_tab[8'h24] = "e"; ascii_tab[8'h2B] = "f";
        ascii_tab[8'h34] = "g"; ascii_tab[8'h33] = "h"; ascii_tab[8'h43] = "i";
        ascii_tab[8'h3B] = "j"; ascii_tab[8'h42] = "k"; ascii_tab[8'h4B] = "l";
        ascii_tab[8'h3A] = "m"; ascii_tab[8'h31] = "n"; ascii_tab[8'h44] = "o";
        ascii_tab[8'h4D] = "p"; ascii_tab[8'h15] = "q"; ascii_tab[8'h2D] = "r";
        ascii_tab[8'h1B] = "s"; ascii_tab[8'h2C] = "t"; ascii_tab[8'h3C] = "u";
        ascii_tab[8'h2A] = "v"; ascii_tab[8'h1D] = "w"; ascii_tab[8'h22] = "x";
        ascii_tab[8'h35] = "y"; ascii_tab[8'h1A] = "z";

        // 数字
        ascii_tab[8'h45] = "0"; ascii_tab[8'h16] = "1"; ascii_tab[8'h1E] = "2";
        ascii_tab[8'h26] = "3"; ascii_tab[8'h25] = "4"; ascii_tab[8'h2E] = "5";
        ascii_tab[8'h36] = "6"; ascii_tab[8'h3D] = "7"; ascii_tab[8'h3E] = "8";
        ascii_tab[8'h46] = "9";

        // 空格
        ascii_tab[8'h29] = 8'h20;

    end

    reg shift_down;
    reg ctrl_down;
    reg [7:0] base_ascii;

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            shift_down   <= 1'b0;
            ctrl_down    <= 1'b0;
            char_valid   <= 1'b0;
            char_ascii   <= 8'h00;
            enter        <= 1'b0;
            backspace    <= 1'b0;
            arrow_up     <= 1'b0;
            arrow_down   <= 1'b0;
            arrow_left   <= 1'b0;
            arrow_right  <= 1'b0;
        end else begin
            // 默认输出都是一个时钟脉冲
            char_valid   <= 1'b0;
            enter        <= 1'b0;
            backspace    <= 1'b0;
            arrow_up     <= 1'b0;
            arrow_down   <= 1'b0;
            arrow_left   <= 1'b0;
            arrow_right  <= 1'b0;

            if (ev_valid) begin
                // 处理修饰键状态（Shift / Ctrl）
                if (!ev_ext && (ev_code == LSHIFT || ev_code == RSHIFT)) begin
                    shift_down <= ev_make;
                end else if (!ev_ext && (ev_code == LCTRL)) begin
                    ctrl_down <= ev_make;
                end
                // 方向键（扩展码）
                if (ev_ext && ev_make) begin
                    case (ev_code)
                        8'h75: arrow_up    <= 1'b1; // 上
                        8'h72: arrow_down  <= 1'b1; // 下
                        8'h6B: arrow_left  <= 1'b1; // 左
                        8'h74: arrow_right <= 1'b1; // 右
                    endcase
                end

                // 普通按键：只在 make 时产生事件
                if (!ev_ext && ev_make) begin
                    // 回车
                    if (ev_code == 8'h5A) begin
                        enter <= 1'b1;
                    end
                    // 退格
                    else if (ev_code == 8'h66) begin
                        backspace <= 1'b1;
                    end
                    // 可打印字符
                    else if (ascii_tab[ev_code] != 8'h00) begin
                        base_ascii = ascii_tab[ev_code];

                        // 字母 + Shift => 大写
                        if (base_ascii >= "a" && base_ascii <= "z" && shift_down)
                            char_ascii <= base_ascii - 8'h20;
                        else
                            char_ascii <= base_ascii;

                        char_valid <= 1'b1;
                    end
                end
            end
        end
    end
endmodule

module text_terminal(
    input  wire       clk,
    input  wire       rstn,          // 低有效

    // 来自键盘的终端事件
    input  wire       char_valid,
    input  wire [7:0] char_ascii,
    input  wire       enter,
    input  wire       backspace,
    input  wire       arrow_up,
    input  wire       arrow_down,
    input  wire       arrow_left,
    input  wire       arrow_right,

    // 给 VGA 的读接口：行列 -> 字符
    input  wire [4:0] rd_row,   // 0..29
    input  wire [6:0] rd_col,   // 0..69
    output reg  [7:0] rd_char,

    // 光标状态
    output reg  [4:0] cursor_row,
    output reg  [6:0] cursor_col,
    output reg        cursor_vis
);
    localparam integer COLS       = 70;
    localparam integer ROWS       = 30;
    localparam [6:0]  PROMPT_COL = 7'd2;    // 提示符之后的位置

    reg [7:0] text_buf [0:ROWS-1][0:COLS-1];

    // 光标闪烁计数
    reg [23:0] blink_cnt;

    integer r, c;
    integer j;
    integer last_col;
    integer min_col;       // 当前行最左可编辑列（行首是 '>' 就是 2，否则 0）
    integer prev_min_col;  // 上一行的最左可编辑列
    reg [7:0] first_char;  // 当前行第 0 列字符
    reg [7:0] prev_first;  // 上一行第 0 列字符

    //光标闪烁
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            blink_cnt  <= 24'd0;
            cursor_vis <= 1'b0;
        end else begin
            blink_cnt <= blink_cnt + 1;
            if (blink_cnt == 24'd0)
                cursor_vis <= ~cursor_vis;
        end
    end

    //文本缓冲和光标更新
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            // 清屏
            for (r = 0; r < ROWS; r = r + 1)
                for (c = 0; c < COLS; c = c + 1)
                    text_buf[r][c] <= 8'h20;   // 空格

            // 第一行提示符 "> "
            cursor_row     <= 5'd0;
            cursor_col     <= PROMPT_COL;
            text_buf[0][0] <= ">";
            text_buf[0][1] <= " ";
        end else begin
            // 先计算当前行的最左可编辑列 min_col
            first_char = text_buf[cursor_row][0];
            if (first_char == ">")
                min_col = PROMPT_COL;
            else
                min_col = 0;

            //方向键移动光标
            if (arrow_left) begin
                if (cursor_col > min_col) begin
                    // 本行内部左移
                    cursor_col <= cursor_col - 1;
                end else if (cursor_col == min_col && cursor_row > 0) begin
                    // 已经到本行最左，再按左键：跳到上一行末尾
                    prev_first = text_buf[cursor_row-1][0];
                    if (prev_first == ">")
                        prev_min_col = PROMPT_COL;
                    else
                        prev_min_col = 0;

                    last_col = prev_min_col;
                    for (j = 0; j < COLS; j = j + 1) begin
                        if (j >= prev_min_col) begin
                            if (text_buf[cursor_row-1][j] != 8'h20)
                                last_col = j;
                        end
                    end

                    cursor_row <= cursor_row - 1;
                    if (last_col < COLS - 1)
                        cursor_col <= last_col + 1;
                    else
                        cursor_col <= COLS - 1;
                end
            end

            if (arrow_right) begin
                if (cursor_col < COLS - 1)
                    cursor_col <= cursor_col + 1;
            end

            if (arrow_up && cursor_row > 0)
                cursor_row <= cursor_row - 1;

            if (arrow_down && cursor_row < ROWS - 1)
                cursor_row <= cursor_row + 1;

            //回车：换行/滚屏
            if (enter) begin
                if (cursor_row == ROWS - 1) begin
                    // 整屏上移一行
                    for (r = 0; r < ROWS-1; r = r + 1)
                        for (c = 0; c < COLS; c = c + 1)
                            text_buf[r][c] <= text_buf[r+1][c];
                    // 清空最后一行
                    for (c = 0; c < COLS; c = c + 1)
                        text_buf[ROWS-1][c] <= 8'h20;

                    cursor_row <= ROWS - 1;
                    // 最后一行行首提示符
                    text_buf[ROWS-1][0] <= ">";
                    text_buf[ROWS-1][1] <= " ";
                end else begin
                    cursor_row <= cursor_row + 1;
                    // 新行行首提示符
                    text_buf[cursor_row+1][0] <= ">";
                    text_buf[cursor_row+1][1] <= " ";
                end
                cursor_col <= PROMPT_COL;
            end

            //Backspace
            else if (backspace) begin
                if (cursor_col > min_col) begin
                    // 本行最左之后还有字符，正常删一个
                    text_buf[cursor_row][cursor_col - 1] <= 8'h20;
                    cursor_col <= cursor_col - 1;
                end
                else if (cursor_col == min_col && cursor_row > 0) begin
                    // 已到本行最左，再退就“删回车”：回到上一行末尾继续删
                    prev_first = text_buf[cursor_row-1][0];
                    if (prev_first == ">")
                        prev_min_col = PROMPT_COL;
                    else
                        prev_min_col = 0;

                    last_col = prev_min_col;
                    for (j = 0; j < COLS; j = j + 1) begin
                        if (j >= prev_min_col) begin
                            if (text_buf[cursor_row-1][j] != 8'h20)
                                last_col = j;
                        end
                    end

                    cursor_row <= cursor_row - 1;
                    if (last_col < COLS - 1)
                        cursor_col <= last_col + 1;
                    else
                        cursor_col <= COLS - 1;
                    // 上一行内容不改，相当于光标回到上一行末尾
                end
            end

            //普通可打印字符
            else if (char_valid) begin
                if (char_ascii >= 8'h20 && char_ascii <= 8'h7e) begin
                    text_buf[cursor_row][cursor_col] <= char_ascii;

                    // 行尾自动换行（续行，不加新的 "> "）
                    if (cursor_col == COLS - 1) begin
                        if (cursor_row == ROWS - 1) begin
                            // 滚屏
                            for (r = 0; r < ROWS-1; r = r + 1)
                                for (c = 0; c < COLS; c = c + 1)
                                    text_buf[r][c] <= text_buf[r+1][c];
                            for (c = 0; c < COLS; c = c + 1)
                                text_buf[ROWS-1][c] <= 8'h20;
                            cursor_row <= ROWS - 1;
                        end else begin
                            cursor_row <= cursor_row + 1;
                        end
                        cursor_col <= 7'd0;  // 续行，从 0 开始，不再加 '>'
                    end else begin
                        cursor_col <= cursor_col + 1;
                    end
                end
            end
        end
    end

    //给 VGA 的读取：带光标覆盖
    always @(*) begin
        rd_char = text_buf[rd_row][rd_col];

        // 光标闪烁：在光标位置显示下划线
        if (rd_row == cursor_row && rd_col == cursor_col && cursor_vis)
            rd_char = 8'h5F; // '_'
    end

endmodule


module font_rom(
    input  wire [7:0] char_code, 
    input  wire [3:0] row,     
    output reg  [8:0] bits      
);
    reg [11:0] font_mem [0:4095];

    // 读取字模文件
    initial begin
        //$readmemh("vga_font.txt", font_mem);

        $readmemh("D:/vivado/lab/mylab11/vga_font.txt", font_mem);
    end

    wire [11:0] raw_word;
    wire [11:0] addr = {char_code, row}; 

    assign raw_word = font_mem[addr];

    always @(*) begin
        bits = raw_word[8:0];
    end
endmodule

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

module vga_ctrl(
    input pclk,
    input reset,
    input [11:0] vga_data,
    output [9:0] h_addr,
    output [9:0] v_addr,
    output hsync,
    output vsync,
    output valid,
    output [3:0] vga_r,
    output [3:0] vga_g,
    output [3:0] vga_b
);
    parameter h_frontporch = 96;
    parameter h_active     = 144;
    parameter h_backporch  = 784;
    parameter h_total      = 800;

    parameter v_frontporch = 2;
    parameter v_active     = 35;
    parameter v_backporch  = 515;
    parameter v_total      = 525;

    reg [9:0] x_cnt, y_cnt;
    wire h_valid, v_valid;

    always @(posedge pclk or posedge reset)
        if (reset)
            x_cnt <= 0;
        else if (x_cnt == h_total - 1)
            x_cnt <= 0;
        else
            x_cnt <= x_cnt + 1;

    always @(posedge pclk or posedge reset)
        if (reset)
            y_cnt <= 0;
        else if (x_cnt == h_total - 1)
            if (y_cnt == v_total - 1)
                y_cnt <= 0;
            else
                y_cnt <= y_cnt + 1;

    assign hsync = (x_cnt < h_frontporch) ? 1'b0 : 1'b1;
    assign vsync = (y_cnt < v_frontporch) ? 1'b0 : 1'b1;

    assign h_valid = (x_cnt >= h_active) && (x_cnt < h_backporch);
    assign v_valid = (y_cnt >= v_active) && (y_cnt < v_backporch);
    assign valid = h_valid && v_valid;

    assign h_addr = h_valid ? (x_cnt - h_active) : 10'd0;
    assign v_addr = v_valid ? (y_cnt - v_active) : 10'd0;

    assign vga_r = valid ? vga_data[11:8] : 4'd0;
    assign vga_g = valid ? vga_data[7:4]  : 4'd0;
    assign vga_b = valid ? vga_data[3:0]  : 4'd0;
endmodule





