`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/09/04 17:14:28
// Design Name: 
// Module Name: mylab2_test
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


module mylab2_test(

    );
     reg [3:0] A;
    reg [3:0] B;
    reg [2:0] ALUctr;
    wire [3:0] F;
    wire cf;
    wire zero;
    wire of;

    mylab2 uut (
        .A(A),
        .B(B),
        .ALUctr(ALUctr),
        .F(F),
        .cf(cf),
        .zero(zero),
        .of(of)
    );

    initial begin
        A = 4'b0000;
        B = 4'b0000;
        ALUctr = 3'b000;  
        
        #10  A = 4'b0010;   B = 4'b0011;   ALUctr = 3'b000; 
        #10  A = 4'b1111;   B = 4'b0001;   ALUctr = 3'b000; 
        #10  A = 4'b0111;   B = 4'b0110;   ALUctr = 3'b000;   

        #10  A = 4'b0101;   B = 4'b0010;   ALUctr = 3'b001; 
        #10  A = 4'b0010;   B = 4'b0100;   ALUctr = 3'b001; 
        #10  A = 4'b0000;   B = 4'b0001;   ALUctr = 3'b001; 

        #10  A = 4'b1010;   B = 4'b0000;   ALUctr = 3'b010; 
        #10  A = 4'b0000;   B = 4'b0000;   ALUctr = 3'b010; 

        #10  A = 4'b1100;   B = 4'b1010;   ALUctr = 3'b011; 
        #10  A = 4'b1100;   B = 4'b1010;   ALUctr = 3'b100;
        #10  A = 4'b1100;   B = 4'b1010;   ALUctr = 3'b101; 

        #10  A = 4'b0011;   B = 4'b0010;   ALUctr = 3'b110; 
        #10  A = 4'b0010;   B = 4'b0011;   ALUctr = 3'b110; 
        #10  A = 4'b1000;  B = 4'b0111;   ALUctr = 3'b110; 
        #10  A = 4'b0111;  B = 4'b1000;   ALUctr = 3'b110; 

        #10  A = 4'b0101;   B = 4'b0101;   ALUctr = 3'b111; 
        #10  A = 4'b0011;   B = 4'b0100;   ALUctr = 3'b111; 

        #10  A = 4'b0000;  B = 4'b0000;  ALUctr = 3'b111; 

        #10 $finish; 
    end

    initial begin
        $monitor($time, " A=%b B=%b ALUctr=%b F=%b cf=%b zero=%b of=%b", A, B, ALUctr, F, cf, zero, of);
    end
endmodule
