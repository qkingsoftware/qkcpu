`timescale 1ns / 1ps

module gpio_pwm_mmio_tb;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg bus_we = 1'b0;
    reg [6:0] bus_addr = 7'd0;
    reg [7:0] bus_wdata = 8'd0;
    wire [7:0] bus_rdata;
    wire mmio_hit;
    reg [7:0] uio_in = 8'd0;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;

    reg [7:0] read_value;
    integer i;
    integer cycle;
    integer high_cycles;

    gpio_pwm dut (
        .clk(clk),
        .rst_n(rst_n),
        .bus_we(bus_we),
        .bus_addr(bus_addr),
        .bus_wdata(bus_wdata),
        .bus_rdata(bus_rdata),
        .mmio_hit(mmio_hit),
        .uio_in(uio_in),
        .uio_out(uio_out),
        .uio_oe(uio_oe)
    );

    always #10 clk = ~clk;

    task check;
        input condition;
        input [8*80-1:0] description;
        begin
            if (condition !== 1'b1)
                $fatal(1, "GPIO/PWM regression failed: %0s", description);
        end
    endtask

    task write_reg;
        input [6:0] address;
        input [7:0] value;
        begin
            @(negedge clk);
            bus_we = 1'b1;
            bus_addr = address;
            bus_wdata = value;
            @(negedge clk);
            bus_we = 1'b0;
            bus_addr = 7'd0;
            bus_wdata = 8'd0;
        end
    endtask

    task read_reg;
        input [6:0] address;
        output reg [7:0] value;
        begin
            @(negedge clk);
            bus_we = 1'b0;
            bus_addr = address;
            @(posedge clk);
            #1;
            value = bus_rdata;
            @(negedge clk);
            bus_addr = 7'd0;
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        uio_in = 8'hA5;

        bus_addr = 7'h5F;
        #1;
        check(mmio_hit == 1'b0, "0x5F is outside the MMIO window");
        bus_addr = 7'h60;
        #1;
        check(mmio_hit == 1'b1, "0x60 starts the MMIO window");
        bus_addr = 7'h7F;
        #1;
        check(mmio_hit == 1'b1, "0x7F ends the MMIO window");
        bus_addr = 7'd0;

        read_reg(7'h79, read_value);
        check(read_value == 8'hFF, "period resets to 0xFF");
        check(uio_oe == 8'h00, "all pins reset to input mode");

        for (i = 0; i < 8; i = i + 1) begin
            write_reg(7'h70 + i, 8'hFF);
            write_reg(7'h60 + i, 8'h01);
            check(uio_oe[i] == 1'b1, "GPIO output mode enables each pin");
            check(uio_out[i] == 1'b0, "0x01 drives each pin low");

            write_reg(7'h60 + i, 8'h03);
            check(uio_out[i] == 1'b1, "0x03 drives each pin high");

            write_reg(7'h60 + i, 8'h02);
            check(uio_oe[i] == 1'b1, "0x02 enables PWM mode on each pin");
            check(uio_out[i] == 1'b1, "0x02 uses each pin's full-duty PWM");

            write_reg(7'h60 + i, 8'h04);
            check(uio_out[i] == 1'b1, "0x04 preserves the pin output value");

            write_reg(7'h60 + i, 8'h00);
            check(uio_oe[i] == 1'b0, "0x00 releases each pin");
            check(uio_out[i] == 1'b1, "input mode preserves the pin output value");

            write_reg(7'h60 + i, 8'h05);
            check(uio_out[i] == 1'b0, "0x05 selects GPIO low output");
            write_reg(7'h60 + i, 8'h07);
            check(uio_out[i] == 1'b1, "0x07 selects GPIO high output");
            write_reg(7'h60 + i, 8'h06);
            check(uio_out[i] == 1'b1, "unsupported even mode writes are ignored");
        end

        for (i = 0; i < 8; i = i + 1) begin
            read_reg(7'h60 + i, read_value);
            check(read_value == {7'd0, uio_in[i]}, "per-pin MMIO read returns its input");

            write_reg(7'h70 + i, i * 8'h11);
            read_reg(7'h70 + i, read_value);
            check(read_value == i * 8'h11, "each PWM duty register reads back its write");
        end

        read_reg(7'h78, read_value);
        check(read_value == 8'hA5, "0x78 reads all input pins");
        read_reg(7'h6F, read_value);
        check(read_value == 8'h00, "unmapped MMIO reads return zero");

        write_reg(7'h79, 8'd7);
        read_reg(7'h79, read_value);
        check(read_value == 8'd7, "PWM period register reads back its write");

        for (i = 0; i < 8; i = i + 1) begin
            write_reg(7'h70 + i, 8'd3);
            write_reg(7'h60 + i, 8'h02);
        end

        high_cycles = 0;
        for (cycle = 0; cycle < 8; cycle = cycle + 1) begin
            @(posedge clk);
            #1;
            if (uio_out == 8'hFF)
                high_cycles = high_cycles + 1;
        end
        check(high_cycles == 3, "3/8 PWM duty produces three high cycles on all pins");

        for (i = 0; i < 8; i = i + 1)
            write_reg(7'h70 + i, 8'hFF);
        for (cycle = 0; cycle < 8; cycle = cycle + 1) begin
            @(posedge clk);
            #1;
            check(uio_out == 8'hFF, "0xFF PWM duty remains high on all pins");
        end

        for (i = 0; i < 8; i = i + 1)
            write_reg(7'h70 + i, 8'h00);
        for (cycle = 0; cycle < 8; cycle = cycle + 1) begin
            @(posedge clk);
            #1;
            check(uio_out == 8'h00, "0x00 PWM duty remains low on all pins");
        end

        $display("GPIO/PWM MMIO regression passed");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "GPIO/PWM MMIO regression timed out");
    end
endmodule
