// -----------------------------------
// Sub-modules for Combinational Logic
// -----------------------------------

// HASH_INIT Operation: XOR with Salt
module init_op_module #(
    parameter N = 32
)(
    input  logic [N-1:0] data,
    output logic [N-1:0] out
);  
    localparam [N-1:0] CONST_SALT  = 32'hA5A55A5A;
    always_comb begin
        out = data ^ CONST_SALT;
    end
endmodule

// HASH_MIX Operation: Rotate and Add Prime
module mix_op_module #(
    parameter N = 32
)(
    input  logic [N-1:0] data,
    output logic [N-1:0] out
);
    localparam [N-1:0] CONST_PRIME = 32'h9E3779B9;
    always_comb begin
        out = {data[N-4:0], data[N-1:N-3]} + CONST_PRIME;
    end
endmodule

// HASH_XOR Operation: XOR with self shifted right
module xor_op_module #(
    parameter N = 32
)(
    input  logic [N-1:0] data,
    output logic [N-1:0] out
);
    always_comb begin
        out = data ^ (data >> 16);
    end
endmodule

// HASH_DIFFUSE Operation: Bitwise NOT
module diffuse_op_module #(
    parameter N = 32
)(
    input  logic [N-1:0] data,
    output logic [N-1:0] out
);
    always_comb begin
        out = ~data;
    end
endmodule

// HASH_SCRAMBLE Operation: Scramble rotation + 1
module scramble_op_module #(
    parameter N = 32
)(
    input  logic [N-1:0] data,
    output logic [N-1:0] out
);
    always_comb begin
        // {internal_reg[3:0], internal_reg[N-1:4]} + 32'd1
        out = {data[3:0], data[N-1:4]} + 32'd1;
    end
endmodule


// ---------------------------
// Main Module: hash_processor
// ---------------------------

// Step 0a - Create a module with input / output variables
module hash_processor_design #(
    // Step 1a - Define parameters
    parameter N = 32,
    parameter W = 8   // Width is 8 bits
)(
    // Step 1b - Define all inputs and output
    input  logic             clk, rst, start, input_enable,
    output logic             output_valid,
    input  logic [W-1:0]     data_in,
    output logic [W-1:0]     data_out
);

    // Step 2 - Create the State Machine Information

    // Step 2a - Create the enum for all the states
    typedef enum logic [3:0] {
        IDLE,
        INPUT,
        HASH_INIT,      // S0
        HASH_MIX,       // S1 (Self Loop 1)
        HASH_XOR,       // S2
        HASH_DIFFUSE,   // S3 (Return Edge 1 -> MIX)
        HASH_SCRAMBLE,  // S4 (Self Loop 2 AND Return Edge 2 -> XOR)
        OUTPUT
    } state_t;

    // Step 2b - Create the state variables for the current and next states
    state_t state, next_state;

    // Step 3 - Set up pipeline logics (registers)
    // Step 3a - Logic to hold the internal processing data
    logic [N-1:0]   internal_reg;

    // Step 3b - Logic to hold output valid
    logic           output_valid_reg;

    // Step 4 - Get the intermediate result wires for the outputs for each state
    // as well as the out_driver_wire to drive the internal_reg
    logic [N-1:0]   init_res_wire;
    logic [N-1:0]   mix_res_wire;
    logic [N-1:0]   xor_res_wire;
    logic [N-1:0]   diffuse_res_wire;
    logic [N-1:0]   scramble_res_wire;
    logic [N-1:0]   out_driver_wire;

    // Step 5 - Create the combinational operations (Module Instantiation)
    init_op_module     #(.N(N)) init_inst     (internal_reg, init_res_wire);
    mix_op_module      #(.N(N)) mix_inst      (internal_reg, mix_res_wire);
    xor_op_module      #(.N(N)) xor_inst      (internal_reg, xor_res_wire);
    diffuse_op_module  #(.N(N)) diffuse_inst  (internal_reg, diffuse_res_wire);
    scramble_op_module #(.N(N)) scramble_inst (internal_reg, scramble_res_wire);


    // Step 6 - Set up the counts
    // Step 6a - Create the counter storage results
    logic [3:0]     io_count;
    logic [3:0]     loop_count;


    // Step 7 - Set up the State Function
    always_ff @(posedge clk or negedge rst) begin

        // Step 7a - Asynchronous rst Case
        if (!rst) begin
            // Step 7b - Set the state to IDLE
            state <= IDLE;
        end

        // Step 7c - Set the state to the next state
        else begin
            state <= next_state;
        end

    end


    // Step 8 - Set up the Combinational Operations for Next State
    always_comb begin

        // Step 8a - Set the next state to state (default)
        next_state = state;

        // Step 8b - Implement the Finite State Machine
        case (state)
            IDLE: begin
                if (start) begin
                    next_state = INPUT;
                end
            end

            INPUT: begin
                // Count to 3 (0,1,2,3) for 4 bytes = 32 bits
                if (io_count == 4'd3 && input_enable) begin
                    next_state = HASH_INIT;
                end
            end

            HASH_INIT: begin
                next_state = HASH_MIX;
            end

            HASH_MIX: begin
                if (loop_count < 4'd3) begin
                    next_state = HASH_MIX; // Stay
                end else begin
                    next_state = HASH_XOR; // Move on
                end
            end

            HASH_XOR: begin
                next_state = HASH_DIFFUSE;
            end

            HASH_DIFFUSE: begin
                // Return Edge 1 Logic:
                if (internal_reg[0] == 1'b1) begin
                    next_state = HASH_MIX;      // Go Back to MIX
                end else begin
                    next_state = HASH_SCRAMBLE;
                end
            end

            HASH_SCRAMBLE: begin
                // Priority 1: Self Loop
                if (loop_count < 4'd1) begin
                    next_state = HASH_SCRAMBLE; // Self Loop
                end
                // Priority 2: Return Edge Logic
                else begin
                    if (internal_reg[N-1] == 1'b0) begin
                        next_state = HASH_XOR;  // Go Back to XOR
                    end else begin
                        next_state = OUTPUT;
                    end
                end
            end

            OUTPUT: begin
                // Count to 3 (0,1,2,3) for 4 bytes
                if (io_count == 4'd3) begin
                    next_state = IDLE;
                end
            end
        endcase
    end


    // Step 9 - Counter Logic (Sequential)
    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            io_count   <= '0;
            loop_count <= '0;
        end
        else begin
            case (state)
                IDLE: begin
                    io_count   <= '0;
                    loop_count <= '0;
                end
                INPUT: begin
                    if (input_enable) io_count <= io_count + 1;
                end
                HASH_INIT: begin
                     io_count <= '0; // Reset IO count for output later
                end
                HASH_MIX: begin
                    loop_count <= loop_count + 1;
                end
                HASH_SCRAMBLE: begin
                    loop_count <= loop_count + 1;
                end
                HASH_XOR, HASH_DIFFUSE: begin
                    loop_count <= '0; // Reset loop count when not in a loop state
                end
                OUTPUT: begin
                    io_count <= io_count + 1;
                end
                default: begin
                    // Hold values
                    io_count   <= io_count;
                    loop_count <= loop_count;
                end
            endcase
        end
    end


    // Step 10 - Register Update Logic
    // Step 10a - Muxing the driver wire based on state
    always_comb begin
        if (!rst) begin
            out_driver_wire = '0;
        end
        else begin
            case(state)
                HASH_INIT:     out_driver_wire = init_res_wire;
                HASH_MIX:      out_driver_wire = mix_res_wire;
                HASH_XOR:      out_driver_wire = xor_res_wire;
                HASH_DIFFUSE:  out_driver_wire = diffuse_res_wire;
                HASH_SCRAMBLE: out_driver_wire = scramble_res_wire;
                default:       out_driver_wire = internal_reg; // Maintain value
            endcase
        end
    end

    // Step 10b - Updating the actual register
    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            internal_reg <= '0;
        end
        else if (state == IDLE) begin
            internal_reg <= '0;
        end
        else if (state == INPUT && input_enable) begin
            // Shift logic from original code
            internal_reg <= {internal_reg[N-W-1:0], data_in};
        end
        // Update if in any of the hashing states
        else if (state == HASH_INIT || state == HASH_MIX ||
                 state == HASH_XOR  || state == HASH_DIFFUSE ||
                 state == HASH_SCRAMBLE) begin
            internal_reg <= out_driver_wire;
        end
        // OUTPUT and default hold value
        else begin
            internal_reg <= internal_reg;
        end
    end


    // Step 11 - Set up printing out the output value
    always_comb begin
        // Step 11a - Default 0
        if (!rst) begin
            data_out = 8'b0;
        end
        else if (state != OUTPUT) begin
            data_out = 8'b0;
        end
        // Step 11b - If in output, slice the register
        else begin
            data_out = internal_reg[io_count*W +: W];
        end
    end

    // Step 12 - (Implemented via out_driver_wire in Step 10a)

    // Step 13 - Set up printing the output valid value
    assign output_valid = (state == OUTPUT);

// Step 0b - Close the module
endmodule

module hash_processor_project #(
    // Step 1a - Define parameters
    parameter N = 32,
    parameter W = 8   // Width is 8 bits
)(
    // Step 1b - Define all inputs and output
    input  wire             clk, rst, start, input_enable,
    output wire             output_valid,
    input  wire [W-1:0]     data_in,
    output wire [W-1:0]     data_out,
        // DFT
          input wire     test_mode,
          input wire     scan_en,
          input wire     tdi,
          input wire     tms,
          output wire     tdo,
        // Power and ground
          inout wire     VDD,
          inout wire     VDD_IO,
          inout wire     VSS,
          inout wire     VSS_IO
);
        // Create IO logic signals
        logic             wire_clk, wire_rst, wire_start, wire_input_enable;
        logic             wire_output_valid;
        logic [W-1:0]     wire_data_in;
        logic [W-1:0]     wire_data_out;
        // DFT
        logic     wire_test_mode;
        logic     wire_scan_en;
        logic     wire_tdi;
        logic     wire_tms;
        logic     wire_tdo;

hash_processor_design #(.N(N), .W(W)) hash_processor_design_inst(
    .clk(wire_clk),
        .rst(wire_rst),
        .start(wire_start),
        .input_enable(wire_input_enable),
    .output_valid(wire_output_valid),
    .data_in(wire_data_int),
    .data_out(wire_data_out)
);
        // Input Pads - 4 pads
        PDDW1216CDG Pad_IO_clk          (.I(1'b0), .OEN(1'b1), .DS(1'b1), .PE(1'b1), .PAD(clk),          .C(wire_clk),          .IE(1'b1));
        PDDW1216CDG Pad_IO_rst          (.I(1'b0), .OEN(1'b1), .DS(1'b1), .PE(1'b1), .PAD(rst),          .C(wire_rst),          .IE(1'b1));
        PDDW1216CDG Pad_IO_start        (.I(1'b0), .OEN(1'b1), .DS(1'b1), .PE(1'b1), .PAD(start),        .C(wire_start),        .IE(1'b1));
        PDDW1216CDG Pad_IO_input_enable (.I(1'b0), .OEN(1'b1), .DS(1'b1), .PE(1'b1), .PAD(input_enable), .C(wire_input_enable), .IE(1'b1));

        // DFT Pads - 5 pads
        PDDW1216CDG Pad_IO_test_mode (.I(1'b0),       .OEN(1'b1), .DS(1'b1), .PE(1'b1), .PAD(test_mode), .C(wire_test_mode), .IE(1'b1));
        PDDW1216CDG Pad_IO_scan_en   (.I(1'b0),       .OEN(1'b1), .DS(1'b1), .PE(1'b1), .PAD(scan_en),   .C(wire_scan_en),   .IE(1'b1));
        PDDW1216CDG Pad_IO_tdi       (.I(1'b0),       .OEN(1'b1), .DS(1'b1), .PE(1'b1), .PAD(tdi),       .C(wire_tdi),       .IE(1'b1));
        PDDW1216CDG Pad_IO_tms       (.I(1'b0),       .OEN(1'b1), .DS(1'b1), .PE(1'b1), .PAD(tms),       .C(wire_tms),       .IE(1'b1));
        PDDW1216CDG Pad_IO_tdo       (.I(wire_tdo),   .OEN(1'b0), .DS(1'b1), .PE(1'b1), .PAD(tdo),       .C(),               .IE(1'b0));

        // IO Power Pads - 2 pads
        PVDD2CDG Pad_VDD_IO(VDD_IO);
        PVSS2CDG Pad_VSS_IO(VSS_IO);

        // Core Power Pads (use positional connection style) - 2 pads
        PVDD1CDG Pad_VDD(.VDD(VDD));
        PVSS3CDG Pad_VSS(.VSS(VSS));

    // Input Pads data_in - 8 pads
    genvar     i;

    generate
       for (i = 0; i < W; i++) begin : gen_input_data_in
         PDDW1216CDG Pad_IO_data_in (
         .I(1'b0), .OEN(1'b1), .DS(1'b1), .PE(1'b1),
         .PAD(data_in[i]),
         .C(wire_data_in[i]),
         .IE(1'b1)
         );
       end
    endgenerate

    // Output Pads data_out - 8 pads
    generate
       for (i = 0; i < W; i++) begin : gen_output_data_out
                PDDW1216CDG Pad_IO_data_out (
                .I(wire_data_out[i]), .OEN(1'b0), .DS(1'b1), .PE(1'b1),
                .PAD(data_out[i]),
                .C(), .IE(1'b0)
                );
       end
    endgenerate
        PDDW1216CDG Pad_IO_output_valid   (.I(wire_output_valid),   .OEN(1'b0), .DS(1'b1), .PE(1'b1), .PAD(output_valid), .C(), .IE(1'b0));
        PDDW1216CDG Pad_IO_blank_0      (.I(1'b0), .OEN(1'b0), .DS(1'b0), .PE(1'b0), .PAD(), .C(), .IE(1'b0));
        PDDW1216CDG Pad_IO_blank_1      (.I(1'b0), .OEN(1'b0), .DS(1'b0), .PE(1'b0), .PAD(), .C(), .IE(1'b0));
        //PDDW1216CDG Pad_IO_blank_2      (.I(1'b0), .OEN(1'b0), .DS(1'b0), .PE(1'b0), .PAD(), .C(), .IE(1'b0));
        //PDDW1216CDG Pad_IO_blank_3      (.I(1'b0), .OEN(1'b0), .DS(1'b0), .PE(1'b0), .PAD(), .C(), .IE(1'b0));
endmodule