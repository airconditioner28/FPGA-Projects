module led_counter(
    input   wire       sysclk,  // 125 MHz system clock external oscillator
    input   wire [3:0] btn,     // 4 buttons, btn[0] is reset
    output  wire [3:0] led      // 4 LEDs that show the top few bits of the counter at human speed
    );
    
    reg [31:0] count;  // declare a 32-bit counter as a register, which gets updated only on a clock
    
    // counter logic
    always @(posedge sysclk) begin
        if (btn[0]) begin
            // synchronous reset: set counter to 0
            count <= 32'd0;
        end else begin
            // increment the counter every clock cycle
            count <= count + 1;
        end
    end
    
    // Assign the 4 most significant bits (MSBs) of the counter to the LED pins
    assign led = count[31:28];  // The 4 MSBs. The fastest LED (bit 28) toggles roughly every 2 seconds
    
endmodule
