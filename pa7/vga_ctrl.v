`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/19 10:22:39
// Design Name: 
// Module Name: vga_ctrl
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

