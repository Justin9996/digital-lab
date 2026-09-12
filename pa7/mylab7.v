`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/19 10:17:45
// Design Name: 
// Module Name: mylab7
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


module top(
    input wire clk,
    input wire reset,
    output wire [3:0] VGA_R,
    output wire [3:0] VGA_G,
    output wire [3:0] VGA_B,
    output wire VGA_HS,
    output wire VGA_VS
);
    reg [24:0] clkdiv = 0;
    wire pclk = clkdiv[1]; 

    always @(posedge clk)
        clkdiv <= clkdiv + 1;

    wire [11:0] vga_data;
    wire [9:0] h_addr, v_addr;
    wire valid;

    // 有效区访问图像数据
    wire [18:0] pixel_addr = valid ? (v_addr * 640 + h_addr) : 19'd0;

    blk_mem_gen_0 mem_inst (
        .clka(pclk),
        .ena(1'b1),
        .addra(pixel_addr),
        .douta(vga_data)
    );

    //VGA 控制器
    vga_ctrl ctrl (
        .pclk(pclk),
        .reset(reset),
        .vga_data(vga_data),
        .h_addr(h_addr),
        .v_addr(v_addr),
        .hsync(VGA_HS),
        .vsync(VGA_VS),
        .valid(valid),
        .vga_r(VGA_R),
        .vga_g(VGA_G),
        .vga_b(VGA_B)
    );
endmodule




