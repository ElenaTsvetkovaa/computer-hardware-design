module dataPipeline(
  input [7:0] addr_in, // address of the memory cell to read/update
  input [2:0] op_in, // the operation passed to the alu
  input [7:0] b_in, // second operand
  input clk,
  input rst
);
  // wires between stages
  wire [7:0] result_s4;
  wire [7:0] addr_s4;
  wire [7:0] result_s5;   
  wire [7:0] data_s2;    
  wire [7:0] data_s2_fwd;      
  wire [7:0] rdata_s2;

  wire hazard_s1_s4;                // same address in S1 and S4
  wire use_s5_fwd;                  // hazard_s1_s4 delayed by one cycle

  // registers for passing the operation and operand_b between clk ticks
  wire [2:0] op_s1, op_s2, op_s3;
  wire [7:0] b_s1, b_s2, b_s3;

  // ---------------- S1 ----------------
  wire [7:0] mem_raddr_s1;
  d_flip_flop mem_raddr_reg (.data_in(addr_in), .clk(clk), .reset(rst), .data_out(mem_raddr_s1));

  wire [7:0] addr_s1;
  d_flip_flop addr_s1_reg (.data_in(addr_in), .clk(clk), .reset(rst), .data_out(addr_s1));

  // save operand b and operation from s1
  d_flip_flop #(.WIDTH(3)) op_s1_reg (.data_in(op_in), .clk(clk), .reset(rst), .data_out(op_s1));
  d_flip_flop b_s1_reg (.data_in(b_in), .clk(clk), .reset(rst), .data_out(b_s1));

  // Hazard check: does the request in S1 use the same address as the one in S4?
  // The result is registered, so it is used one cycle later, in S2.
  assign hazard_s1_s4 = (addr_s1 == addr_s4);
  d_flip_flop_1bit use_s5_fwd_reg (.data_in(hazard_s1_s4), .clk(clk), .reset(rst), .data_out(use_s5_fwd));

  // ---------------- S2 ----------------
  doubleSyncMem Mem(
    .We(1'b0),
    .We1(1'b1),
    .clk(clk),
    .Wdata(8'b0),
    .Wdata1(result_s4),
    .Addr(mem_raddr_s1),
    .Addr1(addr_s4),
    .Rdata(rdata_s2),
    .Rdata1()
  );

  // Forwarding 1: the memory was not updated yet, take the value from S5
  assign data_s2 = (use_s5_fwd == 1'b1) ? result_s5 : rdata_s2;

  wire [7:0] addr_s2;
  d_flip_flop addr_s2_reg (.data_in(addr_s1), .clk(clk), .reset(rst), .data_out(addr_s2));

  // save operand b and operation from s2
  d_flip_flop #(.WIDTH(3)) op_s2_reg (.data_in(op_s1), .clk(clk), .reset(rst), .data_out(op_s2));
  d_flip_flop b_s2_reg (.data_in(b_s1), .clk(clk), .reset(rst), .data_out(b_s2));


  // Forwarding 2: the same address is being written right now in S4, take that result
  assign data_s2_fwd = 
        (addr_s2 == addr_s4) ?
        result_s4 : data_s2;

  // ---------------- S3 ----------------
  wire [7:0] data_s3;
  d_flip_flop data_s3_reg (.data_in(data_s2_fwd), .clk(clk), .reset(rst), .data_out(data_s3));

  wire [7:0] addr_s3;
  d_flip_flop addr_s3_reg (.data_in(addr_s2), .clk(clk), .reset(rst), .data_out(addr_s3));

  // save operand b and operation from s3
  d_flip_flop #(.WIDTH(3)) op_s3_reg (.data_in(op_s2), .clk(clk), .reset(rst), .data_out(op_s3));
  d_flip_flop b_s3_reg (.data_in(b_s2), .clk(clk), .reset(rst), .data_out(b_s3));


  // ---------------- S4 ----------------
  // Forwarding 3: the previous request has the same address, use its fresh result
  wire [7:0] alu_a = (addr_s3 == addr_s4) ? result_s4 : data_s3;

  wire [7:0] alu_result;
  alu alu_inst (.a(alu_a), .b(b_s3), .op(op_s3), .result(alu_result));

  d_flip_flop result_s4_reg (.data_in(alu_result), .clk(clk), .reset(rst), .data_out(result_s4));
  d_flip_flop addr_s4_reg   (.data_in(addr_s3),    .clk(clk), .reset(rst), .data_out(addr_s4));

  // ---------------- S5 ----------------
  d_flip_flop result_s5_reg (.data_in(result_s4), .clk(clk), .reset(rst), .data_out(result_s5));
endmodule