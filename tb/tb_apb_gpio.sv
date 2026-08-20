`timescale 1ns/1ps

module tb_apb_gpio;

  localparam int PAD_NUM = 32;

  //==========================================================
  // APB signals
  //==========================================================
  logic        HCLK;
  logic        HRESETn;
  logic        dft_cg_enable_i;

  logic [11:0] PADDR;
  logic [31:0] PWDATA;
  logic        PWRITE;
  logic        PSEL;
  logic        PENABLE;

  logic [31:0] PRDATA;
  logic        PREADY;
  logic        PSLVERR;

  //==========================================================
  // GPIO signals
  //==========================================================
  logic [PAD_NUM-1:0] gpio_in;
  logic [PAD_NUM-1:0] gpio_in_sync;
  logic [PAD_NUM-1:0] gpio_out;
  logic [PAD_NUM-1:0] gpio_dir;
  logic [PAD_NUM-1:0][3:0] gpio_padcfg;

  logic interrupt;

  //==========================================================
  // Signals for waveform
  //==========================================================
  integer pattern_index;
  logic [31:0] expected_gpio;

  //==========================================================
  // APB GPIO register addresses
  //==========================================================
  localparam logic [11:0] REG_PADDIR = 12'h000;
  localparam logic [11:0] REG_GPIOEN = 12'h004;
  localparam logic [11:0] REG_PADOUT = 12'h00C;

  //==========================================================
  // Instantiate APB GPIO
  //==========================================================
  apb_gpio #(
    .APB_ADDR_WIDTH(12),
    .PAD_NUM(PAD_NUM),
    .NBIT_PADCFG(4)
  ) uut (
    .HCLK            (HCLK),
    .HRESETn         (HRESETn),
    .dft_cg_enable_i (dft_cg_enable_i),

    .PADDR           (PADDR),
    .PWDATA          (PWDATA),
    .PWRITE          (PWRITE),
    .PSEL            (PSEL),
    .PENABLE         (PENABLE),

    .PRDATA          (PRDATA),
    .PREADY          (PREADY),
    .PSLVERR         (PSLVERR),

    .gpio_in        (gpio_in),
    .gpio_in_sync   (gpio_in_sync),
    .gpio_out       (gpio_out),
    .gpio_dir       (gpio_dir),
    .gpio_padcfg    (gpio_padcfg),

    .interrupt      (interrupt)
  );

  //==========================================================
  // Clock: 100 MHz
  //==========================================================
  initial begin
    HCLK = 1'b0;
  end

  always #5 HCLK = ~HCLK;

  //==========================================================
  // APB WRITE TASK
  //==========================================================
  task automatic apb_write(
    input logic [11:0] addr,
    input logic [31:0] data
  );

    begin

      // APB SETUP PHASE
      @(negedge HCLK);

      PADDR   <= addr;
      PWDATA  <= data;
      PWRITE  <= 1'b1;
      PSEL    <= 1'b1;
      PENABLE <= 1'b0;

      // APB ACCESS PHASE
      @(negedge HCLK);

      PENABLE <= 1'b1;

      @(posedge HCLK);

      #1;

      if (!PREADY)
        $fatal(1, "APB PREADY was not asserted!");

      if (PSLVERR)
        $fatal(1, "APB slave reported an error!");

      // Return to IDLE
      @(negedge HCLK);

      PADDR   <= '0;
      PWDATA  <= '0;
      PWRITE  <= 1'b0;
      PSEL    <= 1'b0;
      PENABLE <= 1'b0;

    end

  endtask

  //==========================================================
  // GPIO TEST PATTERN TASK
  //==========================================================
  task automatic drive_pattern(
    input int idx,
    input logic [31:0] value,
    input string name
  );

    begin

      pattern_index = idx;
      expected_gpio = value;

      $display("---------------------------------------------");
      $display("PATTERN %0d: %s", idx, name);
      $display("Expected GPIO = 0x%08h", value);
      $display("---------------------------------------------");

      // Write GPIO output register
      apb_write(REG_PADOUT, value);

      #1;

      // Verify GPIO output
      if (gpio_out !== value) begin

        $fatal(
          1,
          "GPIO ERROR! Expected = 0x%08h, Actual = 0x%08h",
          value,
          gpio_out
        );

      end
      else begin

        $display(
          "PASS: gpio_out = 0x%08h",
          gpio_out
        );

      end

      repeat (4) @(posedge HCLK);

    end

  endtask

  //==========================================================
  // MAIN TEST
  //==========================================================
  initial begin

    // Initial values
    HRESETn         = 1'b0;
    dft_cg_enable_i = 1'b0;

    PADDR           = '0;
    PWDATA          = '0;
    PWRITE          = 1'b0;
    PSEL            = 1'b0;
    PENABLE         = 1'b0;

    gpio_in         = '0;

    pattern_index   = 0;
    expected_gpio   = '0;

    //========================================================
    // RESET
    //========================================================
    repeat (3) @(posedge HCLK);

    HRESETn = 1'b1;

    repeat (2) @(posedge HCLK);

    //========================================================
    // CONFIGURE GPIOs
    //========================================================

    // All GPIOs as OUTPUT
    apb_write(
      REG_PADDIR,
      32'hFFFF_FFFF
    );

    // Enable all GPIOs
    apb_write(
      REG_GPIOEN,
      32'hFFFF_FFFF
    );

    //========================================================
    // PATTERN 1
    // All 32 GPIOs = HIGH
    //========================================================

    drive_pattern(
      1,
      32'hFFFF_FFFF,
      "All 32 GPIOs HIGH"
    );

    //========================================================
    // PATTERN 2
    // Upper 16 = HIGH
    // Lower 16 = LOW
    //========================================================

    drive_pattern(
      2,
      32'hFFFF_0000,
      "Upper 16 HIGH / Lower 16 LOW"
    );

    //========================================================
    // PATTERN 3
    // pin 0 HIGH
    // pin 1 LOW
    // pin 2 HIGH
    // ...
    //========================================================

    drive_pattern(
      3,
      32'h5555_5555,
      "Alternating GPIOs"
    );

    //========================================================
    // PATTERN 4
    // All GPIOs = LOW
    //========================================================

    drive_pattern(
      4,
      32'h0000_0000,
      "All 32 GPIOs LOW"
    );

    //========================================================
    // TEST COMPLETE
    //========================================================

    $display("");
    $display("=============================================");
    $display(" APB GPIO TEST COMPLETED SUCCESSFULLY");
    $display("=============================================");

    #20;

    $finish;

  end

endmodule