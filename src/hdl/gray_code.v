`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/27/2026 07:41:28 AM
// Design Name: 
// Module Name: gray_code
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


module gray_code(
    input  wire clk,
    input  wire reset_n,  // Active low reset
    input  wire duty_cycle,
    input  wire exp_time,
    input  wire [1:0] test_controls,
    input  wire manual_test_enable,
    output reg [1:0] pc_control
    );
    
    wire reset = ~reset_n;
    
    // Registers
    reg [1:0] q, q_next;
    reg [1:0] pc_out;
    reg [15:0] counter;
    reg [15:0] exp_time_reg;
    reg [15:0] countdown;
    
    // Increment q to create counter
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q      <= 2'b00;
            pc_out <= 2'b00;
            counter <= 16'b0;
            exp_time_reg <= 16'd1000;
            countdown <= 16'd100;
        end else begin
            // Convert binary counter to Gray counter
            pc_out[0] = q[0] ^ q[1];
            pc_out[1] = q[1];
            q <= counter / countdown;
            counter <= counter + 1;
        end
    end
    
    // Use manual bits when enabled
    always @(*) begin
        if (manual_test_enable)
            pc_control = test_controls;
        else
            // Convert binary counter to Gray counter
            pc_control = pc_out;
    end
    
endmodule
