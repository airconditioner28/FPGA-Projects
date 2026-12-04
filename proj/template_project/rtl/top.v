// =============================================================================
//  top.v -- template design core: register block + free-running counter + LEDs
//
//  NOTE ON THE NAME: this is NOT the synthesis top. The synthesis top is the block
//  design wrapper (system_wrapper). In the block design this module is added as a
//  "module reference" and connected to the Zynq PS through AXI:
//      PS7 M_AXI_GP0 -> AXI interconnect -> top_0/s_axi    (clock: FCLK_CLK0)
//      top_0/led -> external port "led" (constrained in xdc/pins.xdc)
//
//  [EDIT] LED_SHIFT: which counter bits drive the LEDs. At 100 MHz, bit 24 toggles
//         ~3 Hz and bit 27 ~0.4 Hz. (src.tcl `generics` will override this later.)
// =============================================================================
`timescale 1ns / 1ps

module top #(
    parameter [31:0] ID_VALUE  = 32'h4C41_4231,
    parameter        LED_SHIFT = 24
) (
    // Clock and reset. The attributes let Vivado recognize them as a clock/reset
    // and associate them with the s_axi bus when this module is used in a block design.
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 s_axi_aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF s_axi, ASSOCIATED_RESET s_axi_aresetn" *)
    input  wire        s_axi_aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 s_axi_aresetn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        s_axi_aresetn,

    // AXI4-Lite slave. Vivado infers the "s_axi" interface from these port names.
    input  wire [11:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output wire        s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [11:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output wire [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output wire        s_axi_rvalid,
    input  wire        s_axi_rready,

    output wire [3:0]  led
);

    // Free-running counter, held in reset until the PS releases it.
    reg [31:0] counter;
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) counter <= 32'd0;
        else                counter <= counter + 32'd1;
    end

    assign led = counter[LED_SHIFT +: 4];

    regs #(.ID_VALUE(ID_VALUE)) u_regs (
        .clk        (s_axi_aclk),
        .rst_n      (s_axi_aresetn),
        .awaddr     (s_axi_awaddr),
        .awvalid    (s_axi_awvalid),
        .awready    (s_axi_awready),
        .wdata      (s_axi_wdata),
        .wstrb      (s_axi_wstrb),
        .wvalid     (s_axi_wvalid),
        .wready     (s_axi_wready),
        .bresp      (s_axi_bresp),
        .bvalid     (s_axi_bvalid),
        .bready     (s_axi_bready),
        .araddr     (s_axi_araddr),
        .arvalid    (s_axi_arvalid),
        .arready    (s_axi_arready),
        .rdata      (s_axi_rdata),
        .rresp      (s_axi_rresp),
        .rvalid     (s_axi_rvalid),
        .rready     (s_axi_rready),
        .counter_in (counter)
    );

endmodule
