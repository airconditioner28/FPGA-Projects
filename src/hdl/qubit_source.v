`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/26/2026 08:57:02 PM
// Design Name: 
// Module Name: qubit_source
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

// Using Moore FSM logic

module qubit_source(
    input  wire clk,
    input  wire reset_n,  // Active low reset
    input  wire [1:0] pc_control,
    output wire [4:0] pc_driver1,
    output wire [4:0] pc_driver2
    );
    
    `include "state_encoding.vh"
    
    wire reset = ~reset_n;

    // Edge detection on pc_control
    // Registers
    reg pc_delay1;
    reg pc_delay2;
    
    // Delay signals by one clock cycle
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            pc_delay1 <= 1'b0;
            pc_delay2 <= 1'b0;
        end else begin
            pc_delay1 <= pc_control[0];
            pc_delay2 <= pc_control[1];
        end
    end
    
    // Use edges for FSM transitions
    assign edge1 = pc_delay1 ^ pc_control[0];
    assign edge2 = pc_delay2 ^ pc_control[1];

    // FSM Registers
    reg [1:0]  current_state1, next_state1;
    reg [1:0]  current_state2, next_state2;

    // Next State Logic (Combinational)
    always @(*) begin
        // Default assignment to prevent latches
        next_state1 = current_state1;
        next_state2 = current_state2;
        
        // Next state for pc1
        case (current_state1)
            off0101: if (edge1) next_state1 = on1001;
            on1001:  if (edge1) next_state1 = off1010;
            off1010: if (edge1) next_state1 = on0110;
            on0110:  if (edge1) next_state1 = off0101;
            default:            next_state1 = off0101;
        endcase
        
        // Next state for pc2
        case (current_state2)
            off0101: if (edge2) next_state2 = on1001;
            on1001:  if (edge2) next_state2 = off1010;
            off1010: if (edge2) next_state2 = on0110;
            on0110:  if (edge2) next_state2 = off0101;
            default:               next_state2 = off0101;
        endcase
    end

    // State Memory and Counter
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            current_state1 <= off0101;
            current_state2 <= off0101;
        end else begin
            current_state1 <= next_state1;
            current_state2 <= next_state2;
        end
    end

    // Output Decoding
    bridge_state_decoder bridge_state_dec1(
        .state_in(current_state1),
        .bridge_controls(pc_driver1)
    );
    
    bridge_state_decoder bridge_state_dec2(
        .state_in(current_state2),
        .bridge_controls(pc_driver2)
    );
endmodule
