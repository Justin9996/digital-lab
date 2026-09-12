`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/08/31 17:09:17
// Design Name: 
// Module Name: lab1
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


module lab1(
    input [7:0] X,
    input en,
    output reg valid,
    output [6:0] F
    );
    reg [3:0] m; 
    integer s;
    integer found;
    integer i;
    always @(X or en) begin
        if (X == 8'b0 || en==0) begin
            valid = 0;
            m = 4'b1111; //使用了十进制不能表示的数
        end
        else begin
            valid = 1;
            s = 0;
            found=0;
            for (i = 0; i < 8; i=i+1) begin
                if (X[7 - i] == 1 && found==0) begin
                    s =7 - i;
                    m = s;
                    found=1;
                end
            end 
        end
    end
    bcd7seg bcd1(
        .b(m),
        .h(F)
    );
endmodule


module bcd7seg(
	 input  [3:0] b,
	 output reg [6:0] h
	 );

   //add your code here
	  always @(b) begin 
        case (b)
            4'b0000: h = 7'b1000000;
            4'b0001: h = 7'b1111001; 
            4'b0010: h = 7'b0100100;
            4'b0011: h = 7'b0110000; 
            4'b0100: h = 7'b0011001; 
            4'b0101: h = 7'b0010010; 
            4'b0110: h = 7'b0000010;
            4'b0111: h = 7'b1111000; 
            4'b1000: h = 7'b0000000; 
            4'b1001: h = 7'b0000010; 
            default: h = 7'b1111111; 
        endcase
    end
endmodule
