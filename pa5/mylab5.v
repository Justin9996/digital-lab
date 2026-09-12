`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/09/22 22:02:49
// Design Name: 
// Module Name: mylab5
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


module mylab5(
    input clk,
    input button_clk,
    input load,
    input [7:0] seed,
    output [6:0] seg,
    output [7:0] an
    );
    
    reg [7:0] lfsr_reg;
    
    reg [2:0] button_sync;
    wire button_rise;
    
    wire [3:0] hex_high, hex_low;
    
    always @(posedge clk) begin
        button_sync <= {button_sync[1:0], button_clk};
    end
    
    assign button_rise = (button_sync[2:1] == 2'b01); 
    
    wire feedback;
    assign feedback = lfsr_reg[4] ^ lfsr_reg[3] ^ lfsr_reg[2] ^ lfsr_reg[0];
    
    always @(posedge clk) begin
        if (load) begin
            lfsr_reg <= (seed == 8'b0) ? 8'b00000001 : seed;
        end else if (button_rise) begin
            if (lfsr_reg == 8'b0) begin
                lfsr_reg <= 8'b00000001;
            end else begin
                lfsr_reg <= {feedback, lfsr_reg[7:1]};
            end
        end
    end
    
    assign hex_high = lfsr_reg[7:4]; 
    assign hex_low = lfsr_reg[3:0];  
    
    seg7_display display (
        .clk(clk),
        .data_high(hex_high),
        .data_low(hex_low),
        .seg(seg),
        .an(an)
    );

endmodule

module seg7_display(
    input clk,
    input [3:0] data_high,  
    input [3:0] data_low,   
    output reg [6:0] seg,   
    output reg [7:0] an    
);
    
    reg [19:0] counter;    
    reg [3:0] digit;       
    
    always @(posedge clk) begin
        counter <= counter + 1;
    end
    
    always @(*) begin
        case(counter[19:18])
        2'b00:begin
        an=8'b11111110;
        digit=data_low;
        end
        2'b01:begin
        an=8'b11111101;
        digit=data_high;
        end
        default:begin
        an=8'b11111111;
        digit=4'b0000;
        end
     endcase
     
        case(digit)
            4'h0: seg = 7'b1000000; 
            4'h1: seg = 7'b1111001; 
            4'h2: seg = 7'b0100100; 
            4'h3: seg = 7'b0110000; 
            4'h4: seg = 7'b0011001; 
            4'h5: seg = 7'b0010010; 
            4'h6: seg = 7'b0000010;
            4'h7: seg = 7'b1111000; 
            4'h8: seg = 7'b0000000; 
            4'h9: seg = 7'b0010000; 
            4'hA: seg = 7'b0001000; 
            4'hB: seg = 7'b0000011; 
            4'hC: seg = 7'b1000110; 
            4'hD: seg = 7'b0100001; 
            4'hE: seg = 7'b0000110; 
            4'hF: seg = 7'b0001110; 
            default: seg = 7'b1111111; 
        endcase
    end
endmodule
