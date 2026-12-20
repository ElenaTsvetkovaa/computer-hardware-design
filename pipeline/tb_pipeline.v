module tb_dataPipeline;
  reg [7:0] addr = 0;
  reg [2:0] op = 3'b000;
  reg [7:0] b = 0;
  reg clk = 0;
  reg rst;

  dataPipeline dut (.addr_in(addr), .op_in(op), .b_in(b), .clk(clk), .rst(rst));

  always #5 clk = ~clk;

  always @(negedge clk)
    $display("t=%0t  addr_s4=%0d  result=%0d", $time, dut.addr_s4, dut.result_s4);

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_dataPipeline);

    rst = 0;
    #12 rst = 1;

    //  address     operation    b
    #10 addr = 1; op = 3'b000; b = 5;    // mem[1] = 0 + 5   = 5
    #10 addr = 2; op = 3'b000; b = 3;    // mem[2] = 0 + 3   = 3
    #10 addr = 1; op = 3'b000; b = 2;    // mem[1] = 5 + 2   = 7  
    #10 addr = 1; op = 3'b000; b = 1;    // mem[1] = 7 + 1   = 8  
    #10 addr = 2; op = 3'b000; b = 4;    // mem[2] = 3 + 4   = 7  
    #10 addr = 3; op = 3'b000; b = 10;   // mem[3] = 0 + 10  = 10
    #10 addr = 3; op = 3'b001; b = 4;    // mem[3] = 10 - 4  = 6   
    #10 addr = 3; op = 3'b010; b = 3;    // mem[3] = 6 & 3   = 2   
    #10 addr = 1; op = 3'b001; b = 1;    // mem[1] = 8 - 1   = 7

    #10 addr = 0; op = 3'b000; b = 0;    

    $finish;
  end
endmodule