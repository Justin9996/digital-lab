`timescale 1ns / 1ps

module tb_ps2_keyboard;

    reg clk;         
    reg clrn;         
    reg ps2_clk;       
    reg ps2_data;     

    wire [7:0] an;
    wire [6:0] seg;
    wire [1:0] led;

    initial begin
        clk = 0;
        forever #5 clk = ~clk; 
    end

    always begin
        ps2_clk = 1; repeat (100) @(posedge clk); 
        ps2_clk = 0; repeat (100) @(posedge clk);
    end

    initial begin
        clrn = 0;
        ps2_data = 1; 
        #100;
        clrn = 1;
    end

    keyboard_top uut (
        .clk(clk),
        .clrn(clrn),
        .ps2_clk(ps2_clk),
        .ps2_data(ps2_data),
        .an(an),
        .seg(seg),
        .led(led)
    );

    task send_code;
        input [7:0] code;
        integer i;
        reg parity;
        begin
            parity = ~(^code); 
            $display("[%0t ns] 开始发送 PS/2 扫描码: %02h", $time, code);

            ps2_data = 0;
            @(negedge ps2_clk);

            for (i = 0; i < 8; i = i + 1) begin
                ps2_data = code[i];
                @(negedge ps2_clk);
            end

            ps2_data = parity;
            @(negedge ps2_clk);

            ps2_data = 1;
            @(negedge ps2_clk);

            $display("[%0t ns] 扫描码发送完毕: %02h", $time, code);
        end
    endtask

initial begin
    #1000; 
    $display("=== 开始发送 PS/2 数据 ===");

    $display("[%0t ns] 模拟按下 Shift", $time);
    send_code(8'h12);     
    #20000;

    $display("[%0t ns] 模拟按下 A", $time);
    send_code(8'h1C);      
    #20000;

    $display("[%0t ns] 模拟释放 A", $time);
    send_code(8'hF0);
    send_code(8'h1C);      
    #20000;

    $display("[%0t ns] 模拟释放 Shift", $time);
    send_code(8'hF0);
    send_code(8'h12);       
    #30000;

    $display("[%0t ns] 模拟按下 Ctrl", $time);
    send_code(8'h14);       
    #20000;

    $display("[%0t ns] 模拟按下 C", $time);
    send_code(8'h21);     
    #20000;

    $display("[%0t ns] 模拟释放 C", $time);
    send_code(8'hF0);
    send_code(8'h21);
    #20000;

    $display("[%0t ns] 模拟释放 Ctrl", $time);
    send_code(8'hF0);
    send_code(8'h14);
    #30000;

    $display("[%0t ns] 模拟按下 Z", $time);
    send_code(8'h1A);
    #20000;

    $display("[%0t ns] 模拟释放 Z", $time);
    send_code(8'hF0);
    send_code(8'h1A);
    #20000;

    $display("=== 仿真结束 ===");
    $finish;
end



endmodule
