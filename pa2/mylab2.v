`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/09/04 17:01:01
// Design Name: 
// Module Name: mylab2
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

module mylab2(
    input [3:0] A,
    input [3:0] B,
    input [2:0] ALUctr,
    output reg [3:0] F,
    output reg cf,
    output reg zero,
    output reg of
    );
    wire [3:0] C; 
    wire [3:0] p, g;  
    wire [3:0] B_temp;
    wire t = ALUctr[0];
    wire [3:0] F_arith; 
    

    assign B_temp = (t) ? (~B) : B;
    
    FA_PG fa0(A[0], B_temp[0], t, F_arith[0], p[0], g[0]);
    FA_PG fa1(A[1], B_temp[1], C[0], F_arith[1], p[1], g[1]);
    FA_PG fa2(A[2], B_temp[2], C[1], F_arith[2], p[2], g[2]);
    FA_PG fa3(A[3], B_temp[3], C[2], F_arith[3], p[3], g[3]);
    CLU clu(p, g, t, C); 
    wire signed [3:0] A_signed = A;
    wire signed [3:0] B_signed = B;

always @(*) begin
        cf = 1'b0;
        zero = 1'b0;
        of = 1'b0;
        

        case (ALUctr)
            3'b000: begin 
                F = F_arith;
                of = C[3] ^ C[2];
                zero = ~(|F);
                cf = C[3];
            end
            3'b001: begin 
                F = F_arith;
                of = C[3] ^ C[2];
                zero = ~(|F);
                cf = C[3] ^ t;
            end
            3'b010: begin 
                F = ~A;
                zero = ~(|F);
            end
            3'b011: begin 
                F = A & B;
                zero = ~(|F);
            end
            3'b100: begin 
                F = A | B;
                zero = ~(|F);
            end
            3'b101: begin 
                F = A ^ B;
                zero = ~(|F);
            end
             3'b110: begin 
                F = (A_signed < B_signed) ? 4'b0001 : 4'b0000;
                zero = ~(|F);
            end
            3'b111: begin 
                F = (A == B) ? 4'b0001 : 4'b0000;
                zero = ~(|F);
            end
            default: begin
                F = 4'b0;
            end
        endcase
    end

endmodule

module FA_PG(
    input x,y,cin,
    output f,p,g
);
assign f=x^y^cin;
assign p=x|y;
assign g=x&y;
endmodule

module CLU(
    input [3:0] p, g,
    input c0,
    output [3:0] c
);
    assign c[0]=g[0]|(p[0]&c0);
    assign c[1]=g[1]|(p[1]&g[0])|(p[1]&p[0]&c0);
    assign c[2]=g[2]|(p[2]&g[1])|(&{p[2:1],g[0]})|(&{p[2:0],c0});
    assign c[3]=g[3]|(p[3]&g[2])|(&{p[3:2],g[1]})|(&{p[3:1],g[0]})|(&{p[3:0],c0});
endmodule