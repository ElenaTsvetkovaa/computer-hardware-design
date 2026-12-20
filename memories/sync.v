
module syncMem(
  input We,
  input clk,
  input [7:0] Wdata,
  input [3:0] Addr,
  output [7:0] Rdata
);

  reg [7:0] AsyncMem [0:15];
  
  always @(posedge clk) 
  begin
    if (We) AsyncMem[Addr] <= Wdata;
  end
  
  assign Rdata = AsyncMem[Addr];
  
endmodule


module doubleSyncMem(
  input         We,
  input         We1,
  input         clk,
  input  [7:0]  Wdata,
  input  [7:0]  Wdata1,
  input  [7:0]  Addr,
  input  [7:0]  Addr1,
  output reg [7:0]  Rdata,
  output reg [7:0]  Rdata1
);

    reg [7:0] SyncMem [0:15];


    // Port 0
    always @(posedge clk) 
    begin
      if (We) SyncMem[Addr] <= Wdata;
      if (We1) SyncMem[Addr1] <= Wdata1;
    end

  always @(posedge clk) 
    begin
       Rdata <= SyncMem[Addr];
       Rdata1 <= SyncMem[Addr1];

    end
  
endmodule
