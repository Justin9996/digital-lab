`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/08/31 10:57:09
// Design Name: 
// Module Name: lab1_test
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


module lab1_test( );
    reg [1:0] X0;
    reg [1:0] X1;
    reg [1:0] X2;
    reg [1:0] X3;
    reg [1:0] Y;
    wire [1:0] F;
   
    lab1 i1(
    .X0(X0),
    .X1(X1),
    .X2(X2),
    .X3(X3),
    .Y(Y),
    .F(F)
    );
   initial
    begin
        // --- 测试用例 1：Y = 00，X0 = 00  ---
        X0 = 2'b00;
        X1 = 2'b00;
        X2 = 2'b00;
        X3 = 2'b00;
        Y = 2'b00;
        #10;  // 等待一些时间让电路计算结果
        $display("Test Case 1: Y=%b, X0=%b, X1=%b, X2=%b, X3=%b, F=%b (Expect: %b)", Y, X0, X1, X2, X3, F, X0);
        // 断言：如果 F == X0, 则测试通过！
        if (F !== X0) $error("Test Case 1 FAILED!");

        // --- 测试用例 2：Y = 00，X0 = 11  ---
        X0 = 2'b11;
        X1 = 2'b00;
        X2 = 2'b00;
        X3 = 2'b00;
        Y = 2'b00;
        #10;
        $display("Test Case 2: Y=%b, X0=%b, X1=%b, X2=%b, X3=%b, F=%b (Expect: %b)", Y, X0, X1, X2, X3, F, X0);
        if (F !== X0) $error("Test Case 2 FAILED!");

        // --- 测试用例 3：Y = 01，X1 = 01 ---
        X0 = 2'b00;
        X1 = 2'b01;
        X2 = 2'b00;
        X3 = 2'b00;
        Y = 2'b01;
        #10;
        $display("Test Case 3: Y=%b, X0=%b, X1=%b, X2=%b, X3=%b, F=%b (Expect: %b)", Y, X0, X1, X2, X3, F, X1);
        if (F !== X1) $error("Test Case 3 FAILED!");

        // --- 测试用例 4: Y = 10, X2 = 10---
        X0 = 2'b00;
        X1 = 2'b00;
        X2 = 2'b10;
        X3 = 2'b00;
        Y = 2'b10;
        #10;
        $display("Test Case 4: Y=%b, X0=%b, X1=%b, X2=%b, X3=%b, F=%b (Expect: %b)", Y, X0, X1, X2, X3, F, X2);
        if (F !== X2) $error("Test Case 4 FAILED!");

        // --- 测试用例 5: Y=11, X3=11 ---
        X0 = 2'b00;
        X1 = 2'b00;
        X2 = 2'b00;
        X3 = 2'b11;
        Y = 2'b11;
        #10;
        $display("Test Case 5: Y=%b, X0=%b, X1=%b, X2=%b, X3=%b, F=%b (Expect: %b)", Y, X0, X1, X2, X3, F, X3);
        if (F !== X3) $error("Test Case 5 FAILED!");

        // --- 更多测试用例，覆盖所有情况 ---
        $finish;
    end
 endmodule
