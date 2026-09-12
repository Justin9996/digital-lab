`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/09/07 15:26:51
// Design Name: 
// Module Name: mylab3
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


module mylab3(
    input clk,
    input reset,
    input start_pause,
    output reg [6:0] seg,
    output reg [7:0] an,
    output reg led,
    output reg test_led
    );
     reg [19:0] debounce_counter;
    reg start_pause_db; 
    reg start_pause_prev; 
    
    always @(posedge clk) begin
        if (!reset) begin
            debounce_counter <= 0;
            start_pause_db <= 0;
            start_pause_prev <= 0;
        end else begin
            start_pause_prev <= start_pause_db;
            
            if (start_pause != start_pause_db) begin
                if (debounce_counter < 1000000) begin //10ms消抖时间
                    debounce_counter <= debounce_counter + 1;
                end else begin
                    start_pause_db <= start_pause;
                    debounce_counter <= 0;
                end
            end else begin
                debounce_counter <= 0;
            end
        end
    end

    // 分频器
    reg [27:0] clk_counter;
    reg clk_1hz;
    
    always @(posedge clk) begin
        if (!reset) begin
            clk_counter <= 0;
            clk_1hz <= 0;
        end else begin
            if (clk_counter == 99999999) begin 
                clk_counter <= 0;
                clk_1hz <= 1'b1; 
            end else begin
                clk_counter <= clk_counter + 1;
                clk_1hz <= 1'b0; 
            end
        end
    end
    reg running;  
    reg [5:0] count; // 计数器
    reg [24:0] led_counter; 
    
    
    always @(posedge clk) begin
        if (!reset) begin
            running <= 0;
            count <= 0;
            led <= 0;
            led_counter <= 0;
        end else begin
            if (start_pause_db && !start_pause_prev) begin
                running <= ~running;
            end
            
            if (running) begin
                if (clk_1hz) begin
                    if (count == 59) begin
                        count <= 0;
                        led <= 1; 
                        led_counter <= 0;
                    end else begin
                        count <= count + 1;
                    end
                end
            end
            
           
            if (led) begin
                if (led_counter < 5000000) begin // 0.1秒
                    led_counter <= led_counter + 1;
                end else begin
                    led <= 0;
                    led_counter <= 0;
                end
            end
        end
    end
    
    reg [3:0] digit0; 
    reg [3:0] digit1; 
    
    always @(*) begin
        digit0 = count % 10;
        digit1 = count / 10;
    end
    
    reg [6:0] seg0, seg1; 
    
    always @(*) begin
        case (digit0)
            0: seg0 = 7'b0000001; 
            1: seg0 = 7'b1001111; 
            2: seg0 = 7'b0010010; 
            3: seg0 = 7'b0000110; 
            4: seg0 = 7'b1001100; 
            5: seg0 = 7'b0100100; 
            6: seg0 = 7'b0100000; 
            7: seg0 = 7'b0001111; 
            8: seg0 = 7'b0000000; 
            9: seg0 = 7'b0000100; 
            default: seg0 = 7'b1111111; 
        endcase
        
        case (digit1)
            0: seg1 = 7'b0000001; 
            1: seg1 = 7'b1001111; 
            2: seg1 = 7'b0010010; 
            3: seg1 = 7'b0000110; 
            4: seg1 = 7'b1001100; 
            5: seg1 = 7'b0100100;
            6: seg1 = 7'b0100000; 
            7: seg1 = 7'b0001111; 
            8: seg1 = 7'b0000000; 
            9: seg1 = 7'b0000100; 
            default: seg1 = 7'b1111111; 
        endcase
    end
    
    reg [19:0] refresh_counter;
    reg [1:0] anode_activator;
    
    always @(posedge clk) begin
        if (!reset) begin
            refresh_counter <= 0;
            anode_activator <= 0;
        end else begin
            refresh_counter <= refresh_counter + 1;
            if (refresh_counter == 100000) begin 
                refresh_counter <= 0;
                anode_activator <= anode_activator + 1;
            end
        end
    end
    
    always @(*) begin
        case (anode_activator)
            2'b00: begin
                an = 8'b11111110;
                seg = seg0;       
            end
            2'b01: begin
                an = 8'b11111101; 
                seg = seg1;       
            end
            default: begin
                an = 8'b11111111; 
                seg = 7'b1111111; 
            end
        endcase
    end
   //显示计数器是否工作
   always @(posedge clk) begin
        if (!reset) begin
            test_led <= 0;
        end else begin
            test_led <= running; 
        end
   end 
endmodule
