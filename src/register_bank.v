`default_nettype none

module register_bank (
    input wire clk,
    input wire rst_n,
    input wire write_enable,
    input wire [1:0] write_select,
    input wire [7:0] write_data,
    input wire [1:0] read_select_a,
    input wire [1:0] read_select_b,
    output wire [7:0] read_data_a,
    output wire [7:0] read_data_b,
    output wire read_is_zero_a,
    output wire [31:0] register_values
);
    // QKing here!
    // I wanted to add more, but I used 2 bit binary for the selection process
    // So stuck at 4, time to abuse the dataram for more!
    reg [7:0] regA;
    reg [7:0] regB;
    reg [7:0] regR;
    reg [7:0] regTMP;
    reg [3:0] register_is_zero;

    assign register_values = {regTMP, regR, regB, regA};
    assign read_is_zero_a = register_is_zero[read_select_a];

    assign read_data_a = (read_select_a == 2'b00) ? regA :
                         (read_select_a == 2'b01) ? regB :
                         (read_select_a == 2'b10) ? regR : regTMP;

    assign read_data_b = (read_select_b == 2'b00) ? regA :
                         (read_select_b == 2'b01) ? regB :
                         (read_select_b == 2'b10) ? regR : regTMP;

    always @(posedge clk) begin
        if (!rst_n) begin
            regA   <= 8'b0;
            regB   <= 8'b0;
            regR   <= 8'b0;
            regTMP <= 8'b0;
            register_is_zero <= 4'b1111;
        end else if (write_enable) begin
            case (write_select)
                2'b00: begin
                    regA <= write_data;
                    register_is_zero[0] <= (write_data == 8'd0);
                end
                2'b01: begin
                    regB <= write_data;
                    register_is_zero[1] <= (write_data == 8'd0);
                end
                2'b10: begin
                    regR <= write_data;
                    register_is_zero[2] <= (write_data == 8'd0);
                end
                2'b11: begin
                    regTMP <= write_data;
                    register_is_zero[3] <= (write_data == 8'd0);
                end
            endcase
        end
    end

endmodule

`default_nettype wire
