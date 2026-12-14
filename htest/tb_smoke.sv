`timescale 1ns/1ps
module tb_smoke;
  reg clk = 1'b0;
  always #5 clk = ~clk;

  reg rst_n = 1'b0;
  reg         interrupt_do = 1'b0;
  reg  [7:0]  interrupt_vector = 8'd0;
  wire        interrupt_done;

  wire [31:0] avm_address;
  wire [31:0] avm_writedata;
  wire [3:0]  avm_byteenable;
  wire [2:0]  avm_burstcount;
  wire        avm_write;
  wire        avm_read;
  reg         avm_waitrequest = 1'b0;
  reg         avm_readdatavalid = 1'b0;
  reg  [31:0] avm_readdata = 32'd0;

  wire [15:0] avalon_io_address;
  wire [3:0]  avalon_io_byteenable;
  wire        avalon_io_read;
  reg         avalon_io_readdatavalid = 1'b0;
  reg  [31:0] avalon_io_readdata = 32'd0;
  wire        avalon_io_write;
  wire [31:0] avalon_io_writedata;
  reg         avalon_io_waitrequest = 1'b0;

  ao486 dut (
    .clk(clk),
    .rst_n(rst_n),
    .interrupt_do(interrupt_do),
    .interrupt_vector(interrupt_vector),
    .interrupt_done(interrupt_done),
    .avm_address(avm_address),
    .avm_writedata(avm_writedata),
    .avm_byteenable(avm_byteenable),
    .avm_burstcount(avm_burstcount),
    .avm_write(avm_write),
    .avm_read(avm_read),
    .avm_waitrequest(avm_waitrequest),
    .avm_readdatavalid(avm_readdatavalid),
    .avm_readdata(avm_readdata),
    .avalon_io_address(avalon_io_address),
    .avalon_io_byteenable(avalon_io_byteenable),
    .avalon_io_read(avalon_io_read),
    .avalon_io_readdatavalid(avalon_io_readdatavalid),
    .avalon_io_readdata(avalon_io_readdata),
    .avalon_io_write(avalon_io_write),
    .avalon_io_writedata(avalon_io_writedata),
    .avalon_io_waitrequest(avalon_io_waitrequest)
  );

  // x86 reset vector 0xFFFFFFF0: mov al, 0x42 (B0 42); out 0x80, al (E6 80); jmp $-2 (EB FE)
  reg [2:0]  rd_rem = 3'd0;
  reg [31:0] rd_addr = 32'd0;
  reg        saw_reset_fetch = 1'b0;
  reg        saw_io_out = 1'b0;

  always @(posedge clk) begin
    if (!rst_n) begin
      avm_readdatavalid <= 1'b0;
      avm_readdata      <= 32'd0;
      rd_rem            <= 3'd0;
      saw_reset_fetch   <= 1'b0;
      saw_io_out        <= 1'b0;
    end else begin
      if (avm_read && rd_rem == 3'd0) begin
        if (avm_address == 32'hFFFFFFF0) saw_reset_fetch <= 1'b1;
        avm_readdatavalid <= 1'b1;
        avm_readdata      <= (avm_address == 32'hFFFFFFF0) ? 32'h80E6_42B0 : 32'h9090_FEEB;
        rd_addr           <= avm_address + 32'd4;
        rd_rem            <= (avm_burstcount > 3'd1) ? (avm_burstcount - 3'd1) : 3'd0;
      end else if (rd_rem > 3'd0) begin
        avm_readdatavalid <= 1'b1;
        avm_readdata      <= 32'h9090_FEEB;
        rd_addr           <= rd_addr + 32'd4;
        rd_rem            <= rd_rem - 3'd1;
      end else begin
        avm_readdatavalid <= 1'b0;
      end

      if (avalon_io_write && avalon_io_address == 16'h0080 && avalon_io_writedata[7:0] == 8'h42) begin
        saw_io_out <= 1'b1;
      end
    end
  end

  initial begin
    repeat (10) @(posedge clk);
    rst_n = 1'b1;
    repeat (800) @(posedge clk) begin
      if (saw_reset_fetch && saw_io_out) begin
        $display("AO486_SMOKE_PASS reset_fetch=FFFFFFF0 io_port=0080 val=42");
        $finish;
      end
    end
    $fatal(1, "FAIL: timeout saw_reset_fetch=%0d saw_io_out=%0d", saw_reset_fetch, saw_io_out);
  end
endmodule
