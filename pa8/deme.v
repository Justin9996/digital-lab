module dmem(
    input  [31:0] addr,
    output reg [31:0] dataout,
    input  [31:0] datain,
    input  rdclk,
    input  wrclk,
    input  [2:0] memop,
    input  we
);
    reg [7:0] mem [0:4095];

    wire [11:0] byte_addr = addr[11:0];
    wire [1:0]  off       = addr[1:0]; 
    wire [11:0] aligned   = {addr[11:2], 2'b00};

    always @(posedge wrclk) begin
        if (we) begin
            integer base;
            reg [7:0] orig0, orig1, orig2, orig3;
            reg [31:0] new_word;

            base = aligned; 

            orig0 = mem[base];
            orig1 = mem[base + 1];
            orig2 = mem[base + 2];
            orig3 = mem[base + 3];
            new_word = {orig3, orig2, orig1, orig0};

            case (memop)
                3'b000: begin
                    case (off)
                        2'b00: new_word[7:0]    = datain[7:0];
                        2'b01: new_word[15:8]   = datain[7:0];
                        2'b10: new_word[23:16]  = datain[7:0];
                        2'b11: new_word[31:24]  = datain[7:0];
                    endcase
                end
                3'b001: begin 
                    if (off[1] == 1'b0) begin
                        new_word[15:0]  = {datain[15:8], datain[7:0]};
                    end else begin
                        new_word[31:16] = {datain[15:8], datain[7:0]};
                    end
                end
                3'b010: begin
                    new_word = {datain[31:24], datain[23:16], datain[15:8], datain[7:0]};
                end
                default: begin
                end
            endcase

            mem[base]     <= new_word[7:0];
            mem[base + 1] <= new_word[15:8];
            mem[base + 2] <= new_word[23:16];
            mem[base + 3] <= new_word[31:24];
        end
    end

    always @(posedge rdclk) begin
        integer base;
        reg [7:0] b0, b1, b2, b3;
        base = aligned;
        b0 = mem[base];
        b1 = mem[base + 1];
        b2 = mem[base + 2];
        b3 = mem[base + 3];

        case (memop)
            3'b000: begin 
                case (off)
                    2'b00: dataout <= {{24{b0[7]}}, b0};
                    2'b01: dataout <= {{24{b1[7]}}, b1};
                    2'b10: dataout <= {{24{b2[7]}}, b2};
                    2'b11: dataout <= {{24{b3[7]}}, b3};
                endcase
            end
            3'b001: begin 
                if (off[1] == 1'b0)
                    dataout <= {{16{b1[7]}}, b1, b0};
                else
                    dataout <= {{16{b3[7]}}, b3, b2};
            end
            3'b010: begin 
                dataout <= {b3, b2, b1, b0};
            end
            3'b100: begin 
                case (off)
                    2'b00: dataout <= {24'b0, b0};
                    2'b01: dataout <= {24'b0, b1};
                    2'b10: dataout <= {24'b0, b2};
                    2'b11: dataout <= {24'b0, b3};
                endcase
            end
            3'b101: begin 
                if (off[1] == 1'b0)
                    dataout <= {16'b0, b1, b0};
                else
                    dataout <= {16'b0, b3, b2};
            end
            default: dataout <= 32'b0;
        endcase
    end

endmodule
