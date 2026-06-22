// -----------------------------------------------------------------------------
// Module: hash_processor_tb
// Description: Testbench for the 32-bit Hashing Processor (8-bit I/O).
// -----------------------------------------------------------------------------

module hash_processor_tb;

  // --- Parameters ---
  parameter N = 32;
  parameter W = 8;       
  parameter DELAY_NS = 50;

  // --- Signals ---
  logic             clk, rst, start, input_enable;
  logic [W-1:0]     data_in, data_out;
  logic             output_valid;
  logic [N-1:0] 	result;		// Testbench register to capture full 32-bit output

  // --- DUT Instance ---
  hash_processor_design #(
    .N(N),
    .W(W)
  ) hash_processor_uut (
    .clk(clk),
    .rst(rst),
    .start(start),
    .input_enable(input_enable),
    .output_valid(output_valid),
    .data_in(data_in),
    .data_out(data_out)
  );
  
  // --- Helper Task --- 
  // Generate one clock cycle
  task clock_tick;
    begin
      #DELAY_NS;
      clk = ~clk;
    end
  endtask
  
  // Reset Registers
  task reset;
    begin 
      rst = 0;
      data_in = 0;
      input_enable = 0;
      start = 0;
      result = 0;	// Will be used in OUTPUT testing
    end
  endtask
  
  // Pipeline Inputs
  task pipeline_input(input logic [N-1:0] test_input);
    begin
      // Byte 0
      clock_tick();	// clk = 0
      input_enable = 1;
      data_in = test_input[31:24];      
      clock_tick(); 	// clk = 1

      // Byte 1
      clock_tick();	// clk = 0
      data_in = test_input[23:16];
      clock_tick(); 	// clk = 1

      // Byte 2
      clock_tick(); 	// clk = 0
      data_in = test_input[15:8];
      clock_tick(); 	// clk = 1

      // Byte 3
      clock_tick(); 	// clk = 0
      data_in = test_input[7:0];
      clock_tick(); 	// clk = 1

      clock_tick(); 	// clk = 0
      input_enable = 0;
    end
  endtask
  
  // Pipeline Outputs
  task pipeline_output;
    begin
      // Byte 0
      clock_tick();	// clk = 0
      if (output_valid) result[7:0] = data_out;
      clock_tick(); // clk = 1

      clock_tick();	// clk = 0
      if (output_valid) result[15:8] = data_out;
      clock_tick(); // clk = 1
      
      clock_tick();	// clk = 0
      if (output_valid) result[23:16] = data_out;
      clock_tick(); // clk = 1
      
      clock_tick();	// clk = 0
      if (output_valid) result[31:24] = data_out;
      clock_tick(); // clk = 1
    end
  endtask

  initial begin
    // Get initial values before the loop
    $dumpfile("dump.vcd"); 
    $dumpvars; 
     
    clk = 0;	// 0ns
    
    rst = 0;
    data_in = 0;
    input_enable = 0;
    start = 0;
    result = 0;	// Will be used in OUTPUT testing
    
    #DELAY_NS;	// 50ns
    clk = 1;
    
    #DELAY_NS;	// 100ns
    clk = 0;
    
    rst = 1;	// Put the reset signal back to 1 to allow program to run
    start = 1;	// We will start
    
    #DELAY_NS;	// 150 ns
    clk = 1; 
    
    // ==============================================
    // TEST CASE: input_enable IDLE->INPUT transition
    // ==============================================
    
	#DELAY_NS;	// 200 ns
    clk = 0;
    
    // Current state is INPUT
    // Since N = 32 and W = 8, we will read in 4 times   
    start = 0;
    input_enable = 1;
    
    // =====================================
    // TEST CASE: data_in = 32'h12345678
    // Pipline LSB to MSB one byte at a time
    // =====================================
    data_in = 'h12;      
    
    #DELAY_NS; // 250 ns
    clk = 1;   
    // First byte should be read in
    
    #DELAY_NS; // 300 ns
    clk = 0;
    data_in = 'h34;
    
    #DELAY_NS; // 350 ns
    clk = 1;
    // Second byte should be read in
    
    #DELAY_NS; // 400 ns
    clk = 0;
    data_in = 'h56;
    
    #DELAY_NS; // 450 ns
    clk = 1;
    // Third byte should be read in
    
    #DELAY_NS; // 500 ns
    clk = 0;
    data_in = 'h78;
    
    #DELAY_NS; // 550 ns
    clk = 1;
    // Fourth byte should be read in
    
    // ==================================
    // TEST CASE: Transition to HASH_INIT
    // ==================================
    
    #DELAY_NS; // 600 ns
    clk = 0;
    input_enable = 0;
    
    #DELAY_NS; // 650 ns
    clk = 1;
    // Current state is HASH_INIT
    
    // ========================================
    // TEST CASE: HASH_MIX loop with loop_count
    // ========================================
    
    #DELAY_NS; // 700 ns
    clk = 0;
    
    #DELAY_NS; // 750 ns
    clk = 1;
    // Current state is HASH_MIX
    // First Loop
    
    #DELAY_NS; // 800 ns
    clk = 0;
    // State should remain in HASH_INIT for 4 clock cycles
    // Observe loop_count
    
    #DELAY_NS; // 850 ns
    clk = 1;
    // Second Loop
    
    #DELAY_NS; // 900 ns
    clk = 0;
    
    #DELAY_NS; // 950 ns
    clk = 1;
    // Third Loop
    
    #DELAY_NS; // 1000 ns
    clk = 0;
    
    // =================================
    // TEST CASE: Transition to HASH_XOR
    // =================================
    
    #DELAY_NS; // 1050 ns
    clk = 1;
    // Fourth Loop
    // Current state is state 4: HASH_XOR
    
    #DELAY_NS; // 1100 ns
    clk = 0;
    
    // =====================================
    // TEST CASE: Transition to HASH_DIFFUSE
    // =====================================
    
    #DELAY_NS; // 1150 ns
    clk = 1;
    // Should transition to state 5: HASH_DIFFUSE
    
    #DELAY_NS; // 1200 ns
    clk = 0;
    
    // =====================================
    // TEST CASE: Least Significant Bit == 1
    // internal_reg = 0x9d87cfdd
    // LSB == 1 -> Transition to HASH_MIX
    // =====================================
    
    #DELAY_NS; // 1150 ns
    clk = 1;
    // Should transition to state 3: HASH_MIX
    
    #DELAY_NS; // 1200 ns
    clk = 0;

    // =====================================
    // Back to HASH_MIX loop with loop_count
    // =====================================
    
    #DELAY_NS; // 1250 ns
    clk = 1;
    // Current state is HASH_MIX
    // First Loop
    
    #DELAY_NS; // 1300 ns
    clk = 0;
    // State should remain in HASH_INIT for 4 clock cycles
    // Observe loop_count
    
    #DELAY_NS; // 1350 ns
    clk = 1;
    // Second Loop
    
    #DELAY_NS; // 1400 ns
    clk = 0;
    
    #DELAY_NS; // 1450 ns
    clk = 1;
    // Third Loop
    
    #DELAY_NS; // 1500 ns
    clk = 0;
    
    // ======================
    // Transition to HASH_XOR
    // ======================
    
    #DELAY_NS; // 1550 ns
    clk = 1;
    // Fourth Loop
    // Current state is state 4: HASH_XOR
    
    #DELAY_NS; // 1600 ns
    clk = 0;
    
    // ==========================
    // Transition to HASH_DIFFUSE
    // ==========================
    
    #DELAY_NS; // 1650 ns
    clk = 1;
    // Current state is state 5: HASH_DIFFUSE
    
    #DELAY_NS; // 1700 ns
    clk = 0;
    
    // ======================================
    // TEST CASE: Least Significant Bit == 0
    // internal_reg = 0xfc740ce
    // LSB = 0 -> Transition to HASH_SCRAMBLE
    // ======================================
    
    #DELAY_NS; // 1750 ns
    clk = 1;
    // Current state is state 6: HASH_SCRAMBLE
    
    #DELAY_NS; // 1800 ns
    clk = 0;
    
    // =============================================
    // TEST CASE: HASH_SCRAMBLE loop with loop_count
    // Loop 2 times
    // =============================================
    
    #DELAY_NS; // 1850 ns
    clk = 1;
    // Current state is HASH_SCRAMBLE
    // First Loop
    
    #DELAY_NS; // 1900 ns
    clk = 0;
    // State should remain in HASH_SCRAMBLE for 2 clock cycles
    // Observe loop_count
    
    #DELAY_NS; // 1950 ns
    clk = 1;
    // Second Loop
    
    #DELAY_NS; // 2000 ns
    clk = 0;
    
    // ==========================================
    // TEST CASE: Most Significant Bit
    // internal_reg = 0x1f038bf4 
    // MSB = 0 -> Transition to stage 4: HASH_XOR
    // ==========================================
    
    #DELAY_NS; // 2050 ns
    clk = 1;
    // Current state is HASH_XOR
    
    #DELAY_NS; // 2100 ns
    clk = 0;
    
    // ===================================
    // Transition to stage 5: HASH_DIFFUSE
    // ===================================
    
    #DELAY_NS; // 2150 ns
    clk = 1;
    // Current state is state 5: HASH_DIFFUSE
    
    #DELAY_NS; // 2200 ns
    clk = 0;
    
    // ====================================
    // Transition to stage 6: HASH_SCRAMBLE
    // ====================================
    
    #DELAY_NS; // 2250 ns
    clk = 1;
    // Current state is state 6: HASH_SCRAMBLE
    // First Loop
    
    #DELAY_NS; // 2300 ns
    clk = 0;
    
    #DELAY_NS; // 2350 ns
    clk = 1;
    // Current state is HASH_SCRAMBLE
    // Second Loop
    
    #DELAY_NS; // 2400 ns
    clk = 0;
    
    // ===============================
    // TEST CASE: Most Significant Bit
    // internal_reg = 0xbe0f86cf 
    // MSB = 1 -> Transition to OUTPUT
    // ===============================
    
    // ===============================
    // TEST CASE: OUTPUT pipeline
    // 
    // ===============================
    
    #DELAY_NS; // 2450 ns
    clk = 1;
    // Current state is OUTPUT
    // Capture first byte (Least Significant)
    if (output_valid) result[7:0] = data_out;
    
    #DELAY_NS; // 2500 ns
    clk = 0;
    start = 0;
    
    #DELAY_NS; // 2550 ns
    clk = 1;
    // Current state is OUTPUT
    // Capture second byte
    if (output_valid) result[15:8] = data_out;
    
    #DELAY_NS; // 2600 ns
    clk = 0;
    
    #DELAY_NS; // 2650 ns
    clk = 1;
    // Current state is OUTPUT
    // Capture third byte
    if (output_valid) result[23:16] = data_out;
    
    #DELAY_NS; // 2700 ns
    clk = 0;
    
    #DELAY_NS; // 2750 ns
    clk = 1;
    // Current state is OUTPUT
    // Capture fourth byte (Most Significant)
    if (output_valid) result[31:24] = data_out;
    
    #DELAY_NS; // 2800 ns
    clk = 0;
    
    $display("Input:  32'h12345678");
    $display("Output: 32'h%h", result);
    
    
    // =======================================================
    // TEST CASE: Ensure deterministic output given same input
    // Test input = 32'h12345678 again
    // =======================================================
    
    // Current state is INPUT
    
    // Reset
    reset();
    clock_tick(); 	// clk = 1
    
    // Start
    clock_tick(); 	// clk = 0
    rst = 1;		// Put the reset signal back to 1 to allow program to run
    start = 1;		// We will start
    clock_tick(); 	// clk = 1
    
    // Load in data
    pipeline_input(32'h12345678);
    
    // Loop clock until OUTPUT
    while (!output_valid) begin
      clock_tick();
  	end
    
    // Read output
    pipeline_output();
    
    $display("Input:  32'h12345678");
    $display("Output: 32'h%h", result);
    
    
    // ====================================================
    // TEST CASE: Ensure unique output with different input
    // Test input = 32'h12345678 again
    // ====================================================
    
    // Current state is INPUT
    
    // Reset
    reset();
    clock_tick(); 	// clk = 1
    
    // Start
    clock_tick(); 	// clk = 0
    rst = 1;		// Put the reset signal back to 1 to allow program to run
    start = 1;		// We will start
    clock_tick(); 	// clk = 1
    
    // Load in data
    pipeline_input(32'h7f4b2c1e);
    
    // Loop clock until OUTPUT
    while (!output_valid) begin
      clock_tick();
  	end
    
    // Read output
    pipeline_output();
    
    $display("Input:  32'h7f4b2c1e");
    $display("Output: 32'h%h", result);
    
    $dumpvars; 
  end
endmodule