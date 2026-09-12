`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/09/20 16:36:41
// Design Name: 
// Module Name: mylab4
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


module mylab4(
    input mode,
    input clk,
    input rst,           
    input reg_wr_en,
    input ram_wr_en,
    input [3:0] addr,
    input [3:0] data_in,
    output [6:0] seg,
    output [7:0] an      
);

    wire [7:0] reg_data_out;
    wire [7:0] ram_data_out;
    
    reg [7:0] reg_file [0:15];
    
    initial begin
        $readmemh("mem1.txt", reg_file, 0, 15);
    end
    
    always @(posedge clk) begin
        if (!rst) begin
            reg_file[0] <= 8'h00;
            reg_file[1] <= 8'h01;
            reg_file[2] <= 8'h02;
            reg_file[3] <= 8'h03;
            reg_file[4] <= 8'h04;
            reg_file[5] <= 8'h05;
            reg_file[6] <= 8'h06;
            reg_file[7] <= 8'h07;
            reg_file[8] <= 8'h08;
            reg_file[9] <= 8'h09;
            reg_file[10] <= 8'h0A;
            reg_file[11] <= 8'h0B;
            reg_file[12] <= 8'h0C;
            reg_file[13] <= 8'h0D;
            reg_file[14] <= 8'h0E;
            reg_file[15] <= 8'h0F;
        end else if (reg_wr_en) begin
            reg_file[addr] <= {4'b0000, data_in};
        end
    end
    
    assign reg_data_out = reg_file[addr];
    
    ram_ip ram_instance (
        .clka(clk),
        .wea(ram_wr_en),
        .ena(1'b1),
        .addra(addr),
        .dina({4'b0000, data_in}), 
        .douta(ram_data_out)
    );
    
    // 七段数码管显示模块
    seg7_display seg7 (
        .clk(clk),
        .data1(reg_data_out[7:0]), 
        .data2(ram_data_out[7:0]), 
        .seg(seg),
        .an(an),
        .mode(mode)
    );

endmodule

module seg7_display(
    input clk,
    input [7:0] data1,
    input [7:0] data2,
    input mode,
    output reg [6:0] seg,
    output reg [7:0] an  
);
    
    reg [19:0] counter;  
    reg [3:0] digit;
    
    always @(posedge clk) begin
        counter <= counter + 1;
    end
    
    always @(*) begin
        if(mode==0)begin
        case(counter[19:18])
            2'b00: begin
                an = 8'b11111110; 
                digit = data1[3:0];
            end
            2'b01: begin
                an = 8'b11111101; 
                digit = data1[7:4];
            end
            default: begin
                an = 8'b11111111;
                digit = 4'b0000;
            end
        endcase
      end
      
        else  if(mode==1)begin
        case(counter[19:18])
            2'b00: begin
                an = 8'b11111110; 
                digit = data2[3:0];
            end
            2'b01: begin
                an = 8'b11111101; 
                digit = data2[7:4];
            end
            default: begin
                an = 8'b11111111; 
                digit = 4'b0000;
            end
        endcase
      end
        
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