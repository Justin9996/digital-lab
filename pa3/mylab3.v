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
    input mode_btn,          
    input set_btn,           
    input inc_btn,           
    input dec_btn,            
    output reg [6:0] seg,     
    output reg [7:0] an,      
    output reg alarm_led,     
    output reg mode1_led,     
    output reg mode2_led,     
    output reg mode3_led,     
    output reg mode4_led   
//    output reg set_pos_led0,  
//    output reg set_pos_led1, 
//    output reg set_pos_led2  
);

    
    parameter MODE_CLOCK = 2'b00;    
    parameter MODE_SET_TIME = 2'b01; 
    parameter MODE_SET_ALARM = 2'b10;
    parameter MODE_STOPWATCH = 2'b11;
    
    reg [1:0] current_mode;   
    reg [1:0] set_position;   
    
  
    reg [5:0] hours;          
    reg [5:0] minutes;        
    reg [5:0] seconds;      
    reg clock_running;        
    
    
    reg [5:0] alarm_hours;    
    reg [5:0] alarm_minutes;  
    reg [5:0] alarm_seconds; 
    reg alarm_enabled;      
    
   
    reg [6:0] hundredths;    
    reg [5:0] stopwatch_sec; 
    reg [5:0] stopwatch_min;  
    reg stopwatch_running;    
    
   
    reg [26:0] clk_counter;
    wire clk_1hz;
    wire clk_100hz;
    
    
    reg [19:0] debounce_counter;
    reg [3:0] btn_db;
    reg [3:0] btn_prev; 
    
    
    reg [3:0] digits [0:7];  
    reg [19:0] refresh_counter;
    reg [2:0] anode_activator;
    
    
    wire [3:0] btn_fall;
    
   
    reg blink_flag;
    wire blink_signal;
    
    
    reg [2:0] debug_counter; 
    
    //ÉÁË¸Âß¼­
    always @(posedge clk) begin
        if (reset) begin
            clk_counter <= 0;
            blink_flag <= 0;
        end else begin
            clk_counter <= clk_counter + 1;
            
            
            if (clk_counter == 49999999) begin
                blink_flag <= ~blink_flag;
            end
        end
    end
    
    assign clk_1hz = (clk_counter == 99999999); 
    assign clk_100hz = (clk_counter[19:0] == 999999);
    assign blink_signal = blink_flag; 
    
   
    assign btn_fall = btn_prev & ~btn_db;
    
//°´¼üÏû¶¶
always @(posedge clk) begin
    if (reset) begin
        debounce_counter <= 0;
        btn_db <= 4'b1111; 
        btn_prev <= 4'b1111;
    end else begin
        btn_prev <= btn_db; 

        debounce_counter <= debounce_counter + 1;
        if (debounce_counter == 1000000) begin 
            debounce_counter <= 0;
            btn_db <= {mode_btn, set_btn, inc_btn, dec_btn}; 
        end
    end
end
    
    
//    always @(*) begin
//        set_pos_led0 = (set_position == 0);
//        set_pos_led1 = (set_position == 1);
//        set_pos_led2 = (set_position == 2);
//    end
    
    
    always @(posedge clk) begin
        if (reset) begin
            current_mode <= MODE_CLOCK;
            set_position <= 2;
            mode1_led <= 1'b1;
            mode2_led <= 1'b0;
            mode3_led <= 1'b0;
            mode4_led <= 1'b0;
        end else if (btn_fall[3]) begin 
            
            case (current_mode)
                MODE_CLOCK: current_mode <= MODE_SET_TIME;
                MODE_SET_TIME: current_mode <= MODE_SET_ALARM;
                MODE_SET_ALARM: current_mode <= MODE_STOPWATCH;
                MODE_STOPWATCH: current_mode <= MODE_CLOCK;
            endcase
            
            
            set_position <= 2;
            
           
            mode1_led <= (current_mode == MODE_CLOCK);
            mode2_led <= (current_mode == MODE_SET_TIME);
            mode3_led <= (current_mode == MODE_SET_ALARM);
            mode4_led <= (current_mode == MODE_STOPWATCH);
        end
    end
    
    // Ê±ÖÓÂß¼­
    always @(posedge clk) begin
        if (reset) begin
            hours <= 0;
            minutes <= 0;
            seconds <= 0;
            clock_running <= 1'b1; 
        end else if (current_mode == MODE_CLOCK) begin
            if (btn_fall[2]) begin 
                clock_running <= ~clock_running;
            end
            
            if (clk_1hz && clock_running) begin
                seconds <= seconds + 1;
                if (seconds == 59) begin
                    seconds <= 0;
                    minutes <= minutes + 1;
                    if (minutes == 59) begin
                        minutes <= 0;
                        hours <= hours + 1;
                        if (hours == 23) begin
                            hours <= 0;
                        end
                    end
                end
            end
        end else if (current_mode == MODE_SET_TIME) begin
            // ÉèÖÃÊ±¼äÄ£Ê½
            if (btn_fall[2]) begin 
                set_position <= set_position + 1;
                if (set_position == 3) set_position <= 0;
            end
            
            if (btn_fall[1]) begin 
                case (set_position)
                    0: hours <= (hours == 23) ? 0 : hours + 1; 
                    1: minutes <= (minutes == 59) ? 0 : minutes + 1; 
                    2: seconds <= (seconds == 59) ? 0 : seconds + 1; 
                endcase
            end
            
            if (btn_fall[0]) begin 
                case (set_position)
                    0: hours <= (hours == 0) ? 23 : hours - 1; 
                    1: minutes <= (minutes == 0) ? 59 : minutes - 1; 
                    2: seconds <= (seconds == 0) ? 59 : seconds - 1; 
                endcase
            end
        end
    end
    
    // ÄÖÁåÂß¼­
    always @(posedge clk) begin
        if (reset) begin
            alarm_hours <= 0;
            alarm_minutes <= 0;
            alarm_seconds <= 0;
            alarm_enabled <= 1;
            alarm_led <= 0;
        end else if (current_mode == MODE_SET_ALARM) begin
            if (btn_fall[2]) begin 
                set_position <= set_position + 1;
                if (set_position == 3) begin
                    set_position <= 0;
                end
            end
            
            if (btn_fall[1]) begin 
                case (set_position)
                    0: alarm_hours <= (alarm_hours == 23) ? 0 : alarm_hours + 1; 
                    1: alarm_minutes <= (alarm_minutes == 59) ? 0 : alarm_minutes + 1; 
                    2: alarm_seconds <= (alarm_seconds == 59) ? 0 : alarm_seconds + 1; 
                endcase
            end
            
            if (btn_fall[0]) begin 
                case (set_position)
                    0: alarm_hours <= (alarm_hours == 0) ? 23 : alarm_hours - 1;
                    1: alarm_minutes <= (alarm_minutes == 0) ? 59 : alarm_minutes - 1; 
                    2: alarm_seconds <= (alarm_seconds == 0) ? 59 : alarm_seconds - 1; 
                endcase
            end
        end else if ( hours == alarm_hours && minutes == alarm_minutes && seconds == alarm_seconds) begin
            alarm_led <= blink_signal;
        end else begin
            alarm_led <= 0;
        end
    end
    
    // Ãë±íÂß¼­
    always @(posedge clk) begin
        if (reset) begin
            hundredths <= 0;
            stopwatch_sec <= 0;
            stopwatch_min <= 0;
            stopwatch_running <= 0;
        end else if (current_mode == MODE_STOPWATCH) begin
            if (btn_fall[2]) begin 
                stopwatch_running <= ~stopwatch_running;
            end
            
            if (btn_fall[1] && !stopwatch_running) begin 
               
                hundredths <= 0;
                stopwatch_sec <= 0;
                stopwatch_min <= 0;
            end
            
            if (clk_100hz && stopwatch_running) begin
                hundredths <= hundredths + 1;
                if (hundredths == 99) begin
                    hundredths <= 0;
                    stopwatch_sec <= stopwatch_sec + 1;
                    if (stopwatch_sec == 59) begin
                        stopwatch_sec <= 0;
                        stopwatch_min <= stopwatch_min + 1;
                        if (stopwatch_min == 59) begin
                            stopwatch_min <= 0;
                        end
                    end
                end
            end
        end
    end
    //ÃÔ»óÈËÑÛÂß¼­
    always @(posedge clk) begin
        if (reset) begin
            refresh_counter <= 0;
            anode_activator <= 0;
        end else begin
            refresh_counter <= refresh_counter + 1;
            if (refresh_counter == 100000) begin 
                refresh_counter <= 0;
                anode_activator <= anode_activator + 1;
                if (anode_activator == 7) anode_activator <= 0;
            end
        end
    end
    
   
    always @(*) begin
        case (current_mode)
            MODE_CLOCK: begin
                digits[0] = hours / 10;
                digits[1] = hours % 10;
                digits[2] = 10; 
                digits[3] = minutes / 10;
                digits[4] = minutes % 10;
                digits[5] = 10; 
                digits[6] = seconds / 10;
                digits[7] = seconds % 10;
            end
            MODE_SET_TIME: begin
                digits[0] = (set_position == 0 && blink_signal) ? 11 : hours / 10;
                digits[1] = (set_position == 0 && blink_signal) ? 11 : hours % 10;
                digits[2] = 10; 
                digits[3] = (set_position == 1 && blink_signal) ? 11 : minutes / 10;
                digits[4] = (set_position == 1 && blink_signal) ? 11 : minutes % 10;
                digits[5] = 10; 
                digits[6] = (set_position == 2 && blink_signal) ? 11 : seconds / 10;
                digits[7] = (set_position == 2 && blink_signal) ? 11 : seconds % 10;
            end
            MODE_SET_ALARM: begin
                digits[0] = (set_position == 0 && blink_signal) ? 11 : alarm_hours / 10;
                digits[1] = (set_position == 0 && blink_signal) ? 11 : alarm_hours % 10;
                digits[2] = 10; 
                digits[3] = (set_position == 1 && blink_signal) ? 11 : alarm_minutes / 10;
                digits[4] = (set_position == 1 && blink_signal) ? 11 : alarm_minutes % 10;
                digits[5] = 10; 
                digits[6] = (set_position == 2 && blink_signal) ? 11 : alarm_seconds / 10;
                digits[7] = (set_position == 2 && blink_signal) ? 11 : alarm_seconds % 10;
            end
            MODE_STOPWATCH: begin
                digits[0] = stopwatch_min / 10;
                digits[1] = stopwatch_min % 10;
                digits[2] = 10; 
                digits[3] = stopwatch_sec / 10;
                digits[4] = stopwatch_sec % 10;
                digits[5] = 10; 
                digits[6] = hundredths / 10;
                digits[7] = hundredths % 10;
            end
        endcase
    end
    
    reg [6:0] seg_data;
    always @(*) begin
        case (digits[anode_activator])
            0: seg_data = 7'b0000001; 
            1: seg_data = 7'b1001111; 
            2: seg_data = 7'b0010010; 
            3: seg_data = 7'b0000110; 
            4: seg_data = 7'b1001100; 
            5: seg_data = 7'b0100100; 
            6: seg_data = 7'b0100000; 
            7: seg_data = 7'b0001111; 
            8: seg_data = 7'b0000000; 
            9: seg_data = 7'b0000100; 
            10: seg_data = 7'b1111110; 
            11: seg_data = 7'b1111111; 
            default: seg_data = 7'b1111111; 
        endcase
    end
    
    always @(*) begin
        case (anode_activator)
            0: an = 8'b01111111; 
            1: an = 8'b10111111; 
            2: an = 8'b11011111; 
            3: an = 8'b11101111; 
            4: an = 8'b11110111; 
            5: an = 8'b11111011; 
            6: an = 8'b11111101; 
            7: an = 8'b11111110; 
            default: an = 8'b11111111; 
        endcase
        seg = seg_data;
    end

endmodule
