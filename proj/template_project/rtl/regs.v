// =============================================================================
//  regs.v -- AXI4-Lite slave with three 32-bit registers (template project)
//
//    offset  name     access  meaning
//    0x00    ID       RO      fixed identifier (ID_VALUE), proves the right bitstream is loaded
//    0x04    SCRATCH  RW      software can write anything and read it back (checks the AXI path)
//    0x08    COUNTER  RO      free-running counter, sampled live (see top.v)
//
//  Writes to read-only registers are accepted and ignored (response is always OKAY).
//  Keep this table in sync with sw/board_check.py and sim/test_regs.py.
//  [EDIT] to add a register: widen nothing, add a case in BOTH the write and read decode.
// =============================================================================
`timescale 1ns / 1ps

module regs #(
    parameter [31:0] ID_VALUE = 32'h4C41_4231   // "LAB1" in ASCII
) (
    input  wire        clk,
    input  wire        rst_n,                   // active low

    // AXI4-Lite slave, 12-bit byte address (4 KB window)
    input  wire [11:0] awaddr,
    input  wire        awvalid,
    output wire        awready,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    input  wire        wvalid,
    output wire        wready,
    output wire [1:0]  bresp,
    output reg         bvalid,
    input  wire        bready,
    input  wire [11:0] araddr,
    input  wire        arvalid,
    output wire        arready,
    output reg  [31:0] rdata,
    output wire [1:0]  rresp,
    output reg         rvalid,
    input  wire        rready,

    // Live value shown in the COUNTER register
    input  wire [31:0] counter_in
);

    localparam [9:0] ADDR_ID      = 10'd0;   // word index = byte offset / 4
    localparam [9:0] ADDR_SCRATCH = 10'd1;
    localparam [9:0] ADDR_COUNTER = 10'd2;

    reg [31:0] scratch;

    // ---- write channel: take AW and W together, then answer with B ----------
    wire write_fire = awvalid && wvalid && !bvalid;
    assign awready = write_fire;
    assign wready  = write_fire;
    assign bresp   = 2'b00;                  // OKAY

    always @(posedge clk) begin
        if (!rst_n) begin
            scratch <= 32'd0;
            bvalid  <= 1'b0;
        end else begin
            if (write_fire) begin
                bvalid <= 1'b1;
                case (awaddr[11:2])
                    ADDR_SCRATCH: begin
                        if (wstrb[0]) scratch[7:0]   <= wdata[7:0];
                        if (wstrb[1]) scratch[15:8]  <= wdata[15:8];
                        if (wstrb[2]) scratch[23:16] <= wdata[23:16];
                        if (wstrb[3]) scratch[31:24] <= wdata[31:24];
                    end
                    default: ;               // ID, COUNTER and unmapped: ignored
                endcase
            end else if (bvalid && bready) begin
                bvalid <= 1'b0;
            end
        end
    end

    // ---- read channel: one read at a time ----------------------------------
    wire read_fire = arvalid && !rvalid;
    assign arready = read_fire;
    assign rresp   = 2'b00;                  // OKAY

    always @(posedge clk) begin
        if (!rst_n) begin
            rvalid <= 1'b0;
            rdata  <= 32'd0;
        end else begin
            if (read_fire) begin
                rvalid <= 1'b1;
                case (araddr[11:2])
                    ADDR_ID:      rdata <= ID_VALUE;
                    ADDR_SCRATCH: rdata <= scratch;
                    ADDR_COUNTER: rdata <= counter_in;
                    default:      rdata <= 32'd0;   // unmapped reads return 0
                endcase
            end else if (rvalid && rready) begin
                rvalid <= 1'b0;
            end
        end
    end

endmodule
