module alu(
	input [31:0] dataa,
	input [31:0] datab,
	input [3:0]  ALUctr,
	output less,
	output zero,
	output reg [31:0] aluresult);

//add your code here
    wire signed [31:0] sdataa = dataa;
    wire signed [31:0] sdatab = datab;

    wire slt  = (sdataa < sdatab);  
    wire sltu = (dataa  < datab);  

    reg less_reg;
    always @(*) begin
        case (ALUctr)
            4'b0010: less_reg = slt;    
            4'b1010: less_reg = sltu;   
            default: less_reg = 1'b0;
        endcase
    end 
    assign less = less_reg;

    wire is_sub = (ALUctr == 4'b1000);
    wire [31:0] b_mux = is_sub ? ~datab : datab;
    wire [31:0] sum = dataa + b_mux + is_sub;
    always @(*) begin
        case (ALUctr)
            4'b0000, 4'b1000: aluresult = sum; 
            4'b0001, 4'b1001: aluresult = dataa << datab[4:0]; 
            4'b0010: aluresult = slt  ? 32'b1 : 32'b0; 
            4'b1010: aluresult = sltu ? 32'b1 : 32'b0;  
            4'b0011: aluresult = datab; 
            4'b0100, 4'b1100: aluresult = dataa ^ datab;
            4'b0101: aluresult = dataa >> datab[4:0];
            4'b1101: aluresult = sdataa >>> datab[4:0];
            4'b0110, 4'b1110: aluresult = dataa | datab;
            4'b0111, 4'b1111: aluresult = dataa & datab;
            default: aluresult = 32'b0;
        endcase
    end

    assign zero = ((ALUctr == 4'b0010) || (ALUctr == 4'b1010)) ? 
                  (dataa == datab) : 
                  (aluresult == 32'b0);
endmodule