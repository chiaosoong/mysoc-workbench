/**********************************
* Linear Feedback Shift Register
* x^8 + x^6 + x^5 + x^4 + 1
**********************************/
module LFSR #(
  parameter W    = 8,
  parameter K    = 3,
  parameter SEED = 8'hAC
)(
  input                rst, clk, en,
  output logic [K-1:0] olfsr
);

//--------------------------------------------------
// x^8 + x^6 + x^5 + x^4 + 1
//--------------------------------------------------
  logic         feedback;
  logic [W-1:0] lfsr;
  assign feedback = lfsr[7] ^ lfsr[5] ^ lfsr[4] ^ lfsr[3];
  assign olfsr    = (lfsr[K-1:0] == 0) ? 8'h1 : lfsr[K-1:0];
  always_ff @(posedge clk) begin
    if (rst) begin
      lfsr  <= SEED;
    end
    else if (en) begin
      lfsr  <= {lfsr[W-2:0], feedback};
    end
  end
endmodule
