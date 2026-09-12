`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/08/31 17:13:34
// Design Name: 
// Module Name: lab2_test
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


module lab2_test(

    );
     // Inputs
    reg [7:0] X;
    reg en;

    // Outputs
    wire valid;
    wire [6:0] F;

    // Instantiate the Unit Under Test (UUT)
    lab1 uut (
        .X(X),
        .en(en),
        .valid(valid),
        .F(F)
    );

    // Stimulus
    initial begin
        // Initialize Inputs
        X = 8'b0;
        en = 0;

        // Test case 1:  en is low, output should be invalid
        #10;  // Wait 10 time units
        $display("Test Case 1: en=0, X=%b", X);
        $display("valid = %b, F = %b", valid, F);
        $display("--------------------------");

        // Test case 2: en is high, X is 0 (should still be invalid)
        en = 1;
        X = 8'b0;
        #10;
        $display("Test Case 2: en=1, X=%b", X);
        $display("valid = %b, F = %b", valid, F);
        $display("--------------------------");

        // Test Case 3: en is high, X has multiple 1s (find the FIRST one)
        X = 8'b10011000; // X = 10011000
        #10;
        $display("Test Case 3: en=1, X=%b", X);
        $display("valid = %b, F = %b", valid, F); // valid should be 1
        // F should correspond to the first set bit which is bit 7 : 7'b0000000 == 8 对应数码管
        // (or 0 if X is 0)
        $display("F = %b", F);
        $display("--------------------------");

        // Test Case 4: en is high, X has only one 1 (bit 3)
        X = 8'b00001000; // X = 00001000
        #10;
        $display("Test Case 4: en=1, X=%b", X);
        $display("valid = %b, F = %b", valid, F);  //valid should be 1
        // F shoule correspond to bit 3 (3) -- 7'b1110001
        $display("F = %b", F);
        $display("--------------------------");

          // Test Case 5: en is high, X = 1，只有一位
        X = 8'b10000000; // X = 00001000
        #10;
        $display("Test Case 5: en=1, X=%b", X);
        $display("valid = %b, F = %b", valid, F);  //valid should be 1
        // F shoule correspond to bit 3 (7) -- 7'b0000000
        $display("F = %b", F);
        $display("--------------------------");

        // Add more test cases as needed to cover all scenarios
        // For example, test with different values of X, and enable/disable signals
        // Test cases for the boundary values (0, 000...1, 1000...0)
        // Final case： en 高，X 低位有1
      X = 8'b00000001; // X = 00001000
        #10;
        $display("Test Case 6: en=1, X=%b", X);
        $display("valid = %b, F = %b", valid, F);  //valid should be 1
        // F shoule correspond to bit 3 (7) -- 7'b1110001
        $display("F = %b", F);
        $display("--------------------------");

        $finish;
    end

endmodule
