module rv32ip(
    input         clock,
    input         reset,
    output [31:0] imemaddr,
    input  [31:0] imemdataout,
    output        imemclk,
    output [31:0] dmemaddr,
    input  [31:0] dmemdataout,
    output [31:0] dmemdatain,
    output        dmemrdclk,
    output        dmemwrclk,
    output [2:0]  dmemop,
    output        dmemwe,
    output [31:0] dbgdata
);

wire [31:0] instr;
assign instr = imemdataout;
//IF
reg  [31:0] PC;                 // PC 在下降沿更新
assign imemclk  = clock;        // 指令存储器上升沿读
assign imemaddr = PC;
assign dbgdata  = PC;

wire [31:0] PC_plus4   = PC + 32'd4;

// IF/ID 段寄存器（negedge 写）
reg [31:0] IFID_PC;
reg [31:0] IFID_Inst;

//ID
wire [4:0] rs1_ID = IFID_Inst[19:15];
wire [4:0] rs2_ID = IFID_Inst[24:20];
wire [4:0] rd_ID  = IFID_Inst[11:7];
wire [6:0] op_ID  = IFID_Inst[6:0];
wire [2:0] f3_ID  = IFID_Inst[14:12];
wire [6:0] f7_ID  = IFID_Inst[31:25];

wire        RegWr_ID_raw, ALUAsrc_ID_raw, MemtoReg_ID_raw, MemWr_ID_raw;
wire [1:0]  ALUBsrc_ID_raw;
wire [2:0]  Branch_ID_raw, ExtOp_ID_raw, MemOp_ID_raw;
wire [3:0]  ALUctr_ID_raw;

control u_ctrl_id(
    .op(op_ID), .func3(f3_ID), .func7(f7_ID),
    .ExtOP(ExtOp_ID_raw),
    .RegWr(RegWr_ID_raw),
    .ALUAsrc(ALUAsrc_ID_raw),
    .ALUBsrc(ALUBsrc_ID_raw),
    .ALUctr(ALUctr_ID_raw),
    .Branch(Branch_ID_raw),
    .MemtoReg(MemtoReg_ID_raw),
    .MemWr(MemWr_ID_raw),
    .MemOP(MemOp_ID_raw)
);

wire [31:0] imm_ID;
ext_imm u_imm(.instr(IFID_Inst), .ExtOp(ExtOp_ID_raw), .imm(imm_ID));

// 全 0 指令与 addi x0,x0,0 均当作 NOP
wire is_zero_instr = (IFID_Inst == 32'b0);
wire is_addi_nop   = (IFID_Inst == 32'h0000_0013);
wire is_nop_decode = is_zero_instr | is_addi_nop;

wire        RegWr_ID     = is_nop_decode ? 1'b0   : RegWr_ID_raw;
wire        ALUAsrc_ID   = is_nop_decode ? 1'b0   : ALUAsrc_ID_raw;
wire [1:0]  ALUBsrc_ID   = is_nop_decode ? 2'b00  : ALUBsrc_ID_raw;
wire [3:0]  ALUctr_ID    = is_nop_decode ? 4'b0   : ALUctr_ID_raw;
wire [2:0]  Branch_ID    = is_nop_decode ? 3'b000 : Branch_ID_raw;
wire        MemtoReg_ID  = is_nop_decode ? 1'b0   : MemtoReg_ID_raw;
wire        MemWr_ID     = is_nop_decode ? 1'b0   : MemWr_ID_raw;
wire [2:0]  MemOp_ID     = is_nop_decode ? 3'b000 : MemOp_ID_raw;

wire [31:0] WB_wdata;
wire        RegWr_WB;
wire [4:0]  rd_WB;
wire [31:0] rs1data_ID_raw, rs2data_ID_raw;

myreg myregfile(
    .wr(RegWr_WB), .clk(clock),
    .wraddr(rd_WB), .indata(WB_wdata),
    .readdr_a(rs1_ID), .readdr_b(rs2_ID),
    .outdata_a(rs1data_ID_raw), .outdata_b(rs2data_ID_raw)
);

// WB→ID 前转
wire [31:0] rs1data_ID = (RegWr_WB && rd_WB!=5'b0 && rd_WB==rs1_ID) ? WB_wdata : rs1data_ID_raw;
wire [31:0] rs2data_ID = (RegWr_WB && rd_WB!=5'b0 && rd_WB==rs2_ID) ? WB_wdata : rs2data_ID_raw;

//ID/EX
reg [31:0] IDEX_PC, IDEX_imm, IDEX_rs1data, IDEX_rs2data;
reg [4:0]  IDEX_rs1, IDEX_rs2, IDEX_rd;
reg        IDEX_RegWr, IDEX_ALUAsrc, IDEX_MemtoReg, IDEX_MemWr;
reg [1:0]  IDEX_ALUBsrc;
reg [2:0]  IDEX_Branch, IDEX_MemOp;
reg [3:0]  IDEX_ALUctr;

//EX
// MEM / WB 前转选择
reg [1:0] fwdA_sel, fwdB_sel; 
wire        RegWr_MEM;
wire        MemtoReg_MEM;
wire [4:0]  rd_MEM;
wire [31:0] ALUResult_MEM;

always @(*) begin
    fwdA_sel = 2'b00; fwdB_sel = 2'b00;
    // rs1
    if (RegWr_MEM && rd_MEM!=5'b0 && rd_MEM==IDEX_rs1 && !MemtoReg_MEM) fwdA_sel = 2'b10;
    else if (RegWr_WB && rd_WB!=5'b0 && rd_WB==IDEX_rs1)                fwdA_sel = 2'b01;
    // rs2
    if (RegWr_MEM && rd_MEM!=5'b0 && rd_MEM==IDEX_rs2 && !MemtoReg_MEM) fwdB_sel = 2'b10;
    else if (RegWr_WB && rd_WB!=5'b0 && rd_WB==IDEX_rs2)                fwdB_sel = 2'b01;
end

wire [31:0] rs1_EX = (fwdA_sel==2'b10) ? ALUResult_MEM :
                     (fwdA_sel==2'b01) ? WB_wdata      :
                                         IDEX_rs1data  ;

wire [31:0] rs2_EX = (fwdB_sel==2'b10) ? ALUResult_MEM :
                     (fwdB_sel==2'b01) ? WB_wdata      :
                                         IDEX_rs2data  ;

wire [31:0] ALU_A_EX = (IDEX_ALUAsrc==1'b0) ? rs1_EX : IDEX_PC;
reg  [31:0] ALU_B_EX;
always @(*) begin
    case (IDEX_ALUBsrc)
        2'b00: ALU_B_EX = rs2_EX;
        2'b01: ALU_B_EX = IDEX_imm;
        2'b10: ALU_B_EX = 32'd4;
        default: ALU_B_EX = 32'd0;
    endcase
end

wire less_EX, zero_EX;
wire [31:0] ALUResult_EX;
alu u_alu(
    .dataa(ALU_A_EX), .datab(ALU_B_EX),
    .ALUctr(IDEX_ALUctr),
    .less(less_EX), .zero(zero_EX), .aluresult(ALUResult_EX)
);

// 分支在 EX 判定
wire PCAsrc_EX, PCBsrc_EX;
jump_ctrl u_jc(
    .branch(IDEX_Branch),
    .less(less_EX), .zero(zero_EX),
    .PCAsrc(PCAsrc_EX), .PCBsrc(PCBsrc_EX)
);
wire [31:0] EX_pc_op1 = PCAsrc_EX ? IDEX_imm : 32'd4;
wire [31:0] EX_pc_op2 = PCBsrc_EX ? rs1_EX    : IDEX_PC;
wire [31:0] nextPC_EX = EX_pc_op1 + EX_pc_op2;
wire        take_branch_EX = (PCAsrc_EX | PCBsrc_EX);

//EX/MEM
reg [31:0] EXMEM_ALUResult;
reg [31:0] EXMEM_rs2forward;
reg [4:0]  EXMEM_rd;
reg        EXMEM_RegWr, EXMEM_MemtoReg, EXMEM_MemWr;
reg [2:0]  EXMEM_MemOp;

assign RegWr_MEM     = EXMEM_RegWr;
assign rd_MEM        = EXMEM_rd;
assign ALUResult_MEM = EXMEM_ALUResult;
assign MemtoReg_MEM  = EXMEM_MemtoReg;

//MEM
assign dmemaddr   = EXMEM_ALUResult;
assign dmemdatain = EXMEM_rs2forward;
assign dmemwe     = EXMEM_MemWr;
assign dmemop     = EXMEM_MemOp;
assign dmemrdclk  = clock;     // 读 posedge
assign dmemwrclk  = ~clock;    // 写 negedge（先读后写）

//MEM/WB
reg [31:0] MEMWB_ALUResult, MEMWB_MemOut;
reg [4:0]  MEMWB_rd;
reg        MEMWB_RegWr, MEMWB_MemtoReg;

//WB
assign WB_wdata = MEMWB_MemtoReg ? MEMWB_MemOut : MEMWB_ALUResult;
assign RegWr_WB = MEMWB_RegWr;
assign rd_WB    = MEMWB_rd;

//Hazard / Stall / Flush
wire lw_hazard_EX = EXMEM_MemtoReg && (EXMEM_rd!=5'b0) &&
                    ((EXMEM_rd==IDEX_rs1) || (EXMEM_rd==IDEX_rs2));

wire stallIF = lw_hazard_EX;
wire stallID = lw_hazard_EX;
wire stallEX = lw_hazard_EX;
wire flushEX = lw_hazard_EX;

// flush 在 stall 时被屏蔽
wire flushIF_eff = take_branch_EX & ~stallIF;
wire flushID_eff = take_branch_EX & ~stallID;

//时序更新（全部 negedge）

// PC
wire [31:0] PC_next_IF = take_branch_EX ? nextPC_EX : PC_plus4;
always @(negedge clock) begin
    if (reset)           PC <= 32'b0;
    else if (!stallIF)   PC <= PC_next_IF;
end

// IF/ID
always @(negedge clock) begin
    if (reset) begin
        IFID_PC   <= 32'b0;
        IFID_Inst <= 32'b0;
    end else if (flushIF_eff) begin
        IFID_PC   <= PC;
        IFID_Inst <= 32'b0;           // 清零
    end else if (!stallID) begin
        IFID_PC   <= PC;
        IFID_Inst <= imemdataout;     // posedge 读到的指令此处锁存
    end
end

// ID/EX
always @(negedge clock) begin
    if (reset) begin
        IDEX_PC<=0; IDEX_imm<=0; IDEX_rs1data<=0; IDEX_rs2data<=0;
        IDEX_rs1<=0; IDEX_rs2<=0; IDEX_rd<=0;
        IDEX_RegWr<=0; IDEX_ALUAsrc<=0; IDEX_MemtoReg<=0; IDEX_MemWr<=0;
        IDEX_ALUBsrc<=0; IDEX_Branch<=0; IDEX_MemOp<=0; IDEX_ALUctr<=0;
    end else if (flushID_eff) begin
        IDEX_PC<=0; IDEX_imm<=0; IDEX_rs1data<=0; IDEX_rs2data<=0;
        IDEX_rs1<=0; IDEX_rs2<=0; IDEX_rd<=0;
        IDEX_RegWr<=0; IDEX_ALUAsrc<=0; IDEX_MemtoReg<=0; IDEX_MemWr<=0;
        IDEX_ALUBsrc<=0; IDEX_Branch<=0; IDEX_MemOp<=0; IDEX_ALUctr<=0;
    end else if (stallEX) begin
        if (RegWr_WB && rd_WB!=5'b0 && rd_WB==IDEX_rs1)
            IDEX_rs1data <= WB_wdata;
        if (RegWr_WB && rd_WB!=5'b0 && rd_WB==IDEX_rs2)
            IDEX_rs2data <= WB_wdata;
    end else begin
        IDEX_PC      <= IFID_PC;
        IDEX_imm     <= imm_ID;
        IDEX_rs1data <= rs1data_ID;
        IDEX_rs2data <= rs2data_ID;
        IDEX_rs1     <= rs1_ID;
        IDEX_rs2     <= rs2_ID;
        IDEX_rd      <= rd_ID;
        IDEX_RegWr   <= RegWr_ID;
        IDEX_ALUAsrc <= ALUAsrc_ID;
        IDEX_MemtoReg<= MemtoReg_ID;
        IDEX_MemWr   <= MemWr_ID;
        IDEX_ALUBsrc <= ALUBsrc_ID;
        IDEX_Branch  <= Branch_ID;
        IDEX_MemOp   <= MemOp_ID;
        IDEX_ALUctr  <= ALUctr_ID;
    end
end

// EX/MEM
always @(negedge clock) begin
    if (reset || flushEX) begin
        EXMEM_ALUResult<=0; EXMEM_rs2forward<=0; EXMEM_rd<=0;
        EXMEM_RegWr<=0; EXMEM_MemtoReg<=0; EXMEM_MemWr<=0; EXMEM_MemOp<=0;
    end else begin
        EXMEM_ALUResult <= ALUResult_EX;
        EXMEM_rs2forward<= rs2_EX;
        EXMEM_rd        <= IDEX_rd;
        EXMEM_RegWr     <= IDEX_RegWr;
        EXMEM_MemtoReg  <= IDEX_MemtoReg;
        EXMEM_MemWr     <= IDEX_MemWr;
        EXMEM_MemOp     <= IDEX_MemOp;
    end
end

// MEM/WB
always @(negedge clock) begin
    if (reset) begin
        MEMWB_ALUResult<=0; MEMWB_MemOut<=0; MEMWB_rd<=0;
        MEMWB_RegWr<=0; MEMWB_MemtoReg<=0;
    end else begin
        MEMWB_ALUResult <= EXMEM_ALUResult;
        MEMWB_MemOut    <= dmemdataout;
        MEMWB_rd        <= EXMEM_rd;
        MEMWB_RegWr     <= EXMEM_RegWr;
        MEMWB_MemtoReg  <= EXMEM_MemtoReg;
    end
end

endmodule


module ext_imm(
    input  [31:0] instr,
    input  [2:0]  ExtOp,
    output [31:0] imm
);
    wire [31:0] temp[4:0];
    assign temp[0] = {{20{instr[31]}}, instr[31:20]};                           // I
    assign temp[1] = {instr[31:12], 12'b0};                                     // U
    assign temp[2] = {{20{instr[31]}}, instr[31:25], instr[11:7]};              // S
    assign temp[3] = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8],1'b0}; // B
    assign temp[4] = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21],1'b0}; // J
    assign imm = temp[ExtOp];
endmodule

module control(
    input [6:0] op,
    input [2:0] func3,
    input [6:0] func7,
    output [2:0] ExtOP,
    output RegWr,
    output ALUAsrc,
    output [1:0] ALUBsrc,
    output [3:0] ALUctr,
    output [2:0] Branch,
    output MemtoReg,
    output MemWr,
    output [2:0] MemOP
);
    assign RegWr   = (op[6:2] != 5'b11000) & (op[6:2] != 5'b01000);
    assign MemtoReg= (op[6:2] == 5'b00000);
    assign MemWr   = (op[6:2] == 5'b01000);

    assign MemOP[0] = (op[6:2]==5'b00000 & (func3==3'b001|func3==3'b101))
                    | (op[6:2]==5'b01000 & func3==3'b001);
    assign MemOP[1] = (func3==3'b010)&((op[6:2]==5'b00000)|(op[6:2]==5'b01000)); 
    assign MemOP[2] = (op[6:2]==5'b00000) & (func3==3'b100|func3==3'b101);

    assign ExtOP[2] = (op[6:2] == 5'b11011);
    assign ExtOP[1] = (op[6:2] == 5'b11000) | (op[6:2] == 5'b01000);
    assign ExtOP[0] = (op[6:2] == 5'b01101) | (op[6:2] == 5'b00101) | (op[6:2] == 5'b11000);

    assign Branch[2] = op[6:2]==5'b11000;
    assign Branch[1] = (op[6:2]==5'b11001) | (op[6:2]==5'b11000 & (func3==3'b100|func3==3'b101|func3==3'b110|func3==3'b111));
    assign Branch[0] = (op[6:2]==5'b11011) | (op[6:2]==5'b11000 & (func3==3'b001|func3==3'b101|func3==3'b111));

    assign ALUAsrc    = (op[6:2]==5'b00101 | op[6:2]==5'b11011 | op[6:2]==5'b11001);
    assign ALUBsrc[0] = (op[6:2]==5'b00000 | op[6:2]==5'b01000 | op[6:2]==5'b01101 | op[6:2]==5'b00101 | op[6:2]==5'b00100);
    assign ALUBsrc[1] = (op[6:2]==5'b11011 | op[6:2]==5'b11001);

    wire a3_00100 = (func3==3'b011) | (func3==3'b101 & func7[5]);
    wire a3_01100 = (func3==3'b000 & func7[5]) | (func3==3'b101 & func7[5]) | (func3==3'b011 & ~func7[5]);
    wire a3_11000 = (func3==3'b110) | (func3==3'b111);
    assign ALUctr[3] = (op[6:2]==5'b00100 & a3_00100) | (op[6:2]==5'b01100 & a3_01100) | (op[6:2]==5'b11000 & a3_11000);

    wire a2_00100 = (func3==3'b101)|(func3==3'b100)|(func3==3'b110)|(func3==3'b111);
    wire a2_01100 = (func3==3'b101)|(func3==3'b100 & ~func7[5])|(func3==3'b110 & ~func7[5])|(func3==3'b111 & ~func7[5]);
    assign ALUctr[2] = (op[6:2]==5'b00100 & a2_00100) | (op[6:2]==5'b01100 & a2_01100);

    wire a1_00100 = (func3==3'b010)|(func3==3'b011)|(func3==3'b110)|(func3==3'b111);
    wire a1_01100 = (func3==3'b010 & ~func7[5])|(func3==3'b011 & ~func7[5])|(func3==3'b110 & ~func7[5])|(func3==3'b111 & ~func7[5]);
    assign ALUctr[1] = (op[6:2]==5'b01101) | (op[6:2]==5'b00100 & a1_00100) | (op[6:2]==5'b01100 & a1_01100) | (op[6:2]==5'b11000);

    wire a0_00100 = (func3==3'b111)|(func3==3'b101)|(func3==3'b001 & ~func7[5]);
    wire a0_01100 = (func3==3'b001 & ~func7[5])|(func3==3'b101)|(func3==3'b111 & ~func7[5]);
    assign ALUctr[0] = (op[6:2]==5'b01101) | (op[6:2]==5'b00100 & a0_00100) | (op[6:2]==5'b01100 & a0_01100);
endmodule

module jump_ctrl(
    input  [2:0] branch,
    input        less,
    input        zero,
    output       PCAsrc,
    output       PCBsrc
);
    assign PCAsrc = (branch==3'b001) | (branch==3'b010)
                  | (branch==3'b100 &  zero)
                  | (branch==3'b101 & ~zero)
                  | (branch==3'b110 &  less)
                  | (branch==3'b111 & ~less);
    assign PCBsrc = (branch==3'b010); // JALR
endmodule

module alu(
    input  [31:0] dataa,
    input  [31:0] datab,
    input  [3:0]  ALUctr,
    output        less,
    output        zero,
    output reg [31:0] aluresult
);
    wire al, lr, us, add_or_sub;
    alu_ctr uac(.ALUctr(ALUctr), .al(al), .lr(lr), .us(us), .add_or_sub(add_or_sub));

    wire cf, of;
    wire [31:0] adder_re, cmp_re, shf_re, or_re, and_re, xor_re;
    assign or_re  = dataa | datab;
    assign and_re = dataa & datab;
    assign xor_re = dataa ^ datab;
    assign cmp_re = us ? ((of^adder_re[31])&(|adder_re)) : cf;

    barrel ubar(.indata(dataa), .shamt(datab[4:0]), .lr(lr), .al(al), .outdata(shf_re));
    adder  uadd(.A(dataa), .B(datab), .subctr(add_or_sub), .F(adder_re), .cf(cf), .of(of));

    assign less = cmp_re[0];
    assign zero = (ALUctr[2:0]==3'b010) ? ~(|adder_re) : ~(|aluresult);

    always @(*) begin
        case (ALUctr[2:0])
            3'b000: aluresult = adder_re;
            3'b001: aluresult = shf_re;
            3'b010: aluresult = cmp_re;
            3'b011: aluresult = datab;
            3'b100: aluresult = xor_re;
            3'b101: aluresult = shf_re;
            3'b110: aluresult = or_re;
            3'b111: aluresult = and_re;
            default: aluresult = 32'b0;
        endcase
    end
endmodule

module adder(input [31:0]A,input [31:0]B,input subctr,
               output [31:0]F,output cf,output of);
    wire [31:0] temp = ({32{subctr}} ^ B);
    wire        temp_cf;
    assign {temp_cf,F} = A + temp + subctr;
    assign cf = temp_cf ^ subctr;
    assign of = (A[31]==temp[31]) && (A[31]!=F[31]);
endmodule

module alu_ctr(
    input  [3:0] ALUctr,
    output       al,
    output       lr,
    output       us,
    output       add_or_sub
);
    assign al         = (ALUctr==4'b1101);
    assign lr         = (ALUctr[2:0]==3'b001);
    assign us         = (ALUctr==4'b0010);
    assign add_or_sub = (ALUctr!=4'b0000);
endmodule

module barrel(
    input  [31:0] indata,
    input  [4:0]  shamt,
    input         lr,
    input         al,
    output reg [31:0] outdata
);
    reg [31:0] t0,t1,t2,t3,t4;
    always @(*) begin
        t0 = shamt[0] ? ({lr?indata[30:0]:{al?indata[31]:1'b0,indata[31:1]}, lr?1'b0:1'bx}) : indata;
        case ({lr,al})
            2'b00: t0 = shamt[0]? {1'b0,       indata[31:1]} : indata;
            2'b01: t0 = shamt[0]? {indata[31], indata[31:1]} : indata;
            2'b10: t0 = shamt[0]? {indata[30:0],1'b0}        : indata;
            2'b11: t0 = shamt[0]? {indata[30:0],1'b0}        : indata;
        endcase
        case ({lr,al})
            2'b00: t1 = shamt[1]? {2'b0,        t0[31:2]} : t0;
            2'b01: t1 = shamt[1]? {{2{t0[31]}}, t0[31:2]} : t0;
            2'b10: t1 = shamt[1]? {t0[29:0],2'b0}         : t0;
            2'b11: t1 = shamt[1]? {t0[29:0],2'b0}         : t0;
        endcase
        case ({lr,al})
            2'b00: t2 = shamt[2]? {4'b0,         t1[31:4]} : t1;
            2'b01: t2 = shamt[2]? {{4{t1[31]}},  t1[31:4]} : t1;
            2'b10: t2 = shamt[2]? {t1[27:0],4'b0}          : t1;
            2'b11: t2 = shamt[2]? {t1[27:0],4'b0}          : t1;
        endcase
        case ({lr,al})
            2'b00: t3 = shamt[3]? {8'b0,         t2[31:8]} : t2;
            2'b01: t3 = shamt[3]? {{8{t2[31]}},  t2[31:8]} : t2;
            2'b10: t3 = shamt[3]? {t2[23:0],8'b0}          : t2;
            2'b11: t3 = shamt[3]? {t2[23:0],8'b0}          : t2;
        endcase
        case ({lr,al})
            2'b00: t4 = shamt[4]? {16'b0,         t3[31:16]} : t3;
            2'b01: t4 = shamt[4]? {{16{t3[31]}},  t3[31:16]} : t3;
            2'b10: t4 = shamt[4]? {t3[15:0],16'b0}          : t3;
            2'b11: t4 = shamt[4]? {t3[15:0],16'b0}          : t3;
        endcase
        outdata = t4;
    end
endmodule

module myreg(
    input         wr, clk,
    input  [4:0]  wraddr,
    input  [31:0] indata,
    input  [4:0]  readdr_a,
    input  [4:0]  readdr_b,
    output [31:0] outdata_a,
    output [31:0] outdata_b
);
    integer i;
    reg [31:0] regs[31:0];
    initial begin
        for (i=0;i<32;i=i+1) regs[i]=32'b0;
    end
    // 寄存器写在上升沿
    always @(posedge clk) begin
        if (wr && wraddr!=5'b0) regs[wraddr] <= indata;
    end
    assign outdata_a = regs[readdr_a];
    assign outdata_b = regs[readdr_b];
endmodule
