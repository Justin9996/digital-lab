module rv32is(
	input 	clock,
	input 	reset,
	output [31:0] imemaddr,
	input  [31:0] imemdataout,
	output 	imemclk,
	output [31:0] dmemaddr,
	input  [31:0] dmemdataout,
	output [31:0] dmemdatain,
	output 	dmemrdclk,
	output	dmemwrclk,
	output [2:0] dmemop,
	output	dmemwe,
	output [31:0] dbgdata);
//add your code here

//译码
wire [4:0] rs1, rs2, rd;
wire [6:0] op;
wire [2:0] func3;
wire [6:0] func7;
assign rs1 = imemdataout[19:15];
assign rs2 = imemdataout[24:20];
assign rd = imemdataout[11:7];
assign op = imemdataout[6:0];
assign func3 = imemdataout[14:12];
assign func7 = imemdataout[31:25];

wire [31:0] next_pc;
reg [31:0] now_pc;
initial begin
	now_pc = 32'b0;
end

//控制信号
wire RegWr, ALUAsrc, MemtoReg, MemWr;
wire [1:0] ALUBsrc;
wire [2:0] branch, ExtOp, MemOp;
wire [3:0] ALUctr;
control mycontrol(
    .op(op),
    .func3(func3),
    .func7(func7),
    .ExtOP(ExtOp),
    .RegWr(RegWr),
    .ALUAsrc(ALUAsrc),
    .ALUBsrc(ALUBsrc),
    .ALUctr(ALUctr),
    .Branch(branch),
    .MemtoReg(MemtoReg),
    .MemWr(MemWr),
    .MemOP(MemOp)
);

//寄存器堆
wire [31:0] register_a, register_b;
wire [31:0] indata;
myreg myregfile(
    .wr(RegWr),
	.clk(clock),
	.wraddr(rd),
	.indata(indata),
	.readdr_a(rs1),
	.readdr_b(rs2),
	.outdata_a(register_a),
	.outdata_b(register_b)
);

//立即数
wire [31:0] imm;
ext_imm my_imm_gen(
	.instr(imemdataout),
	.ExtOp(ExtOp),
	.imm(imm)
);

//ALU输入选择
wire [31:0] ALU_op_a;
reg [31:0] ALU_op_b;
assign ALU_op_a = (ALUAsrc == 1'b0) ? register_a : now_pc;
always @(ALUBsrc or register_b or imm) begin
	if(ALUBsrc == 2'b00)
		ALU_op_b = register_b;
	else if(ALUBsrc == 2'b01)
		ALU_op_b = imm;
	else 
		ALU_op_b = 32'd4;
end

//比较标志
wire less, zero;
wire [31:0] alu_result;
 alu my_alu(
	.dataa(ALU_op_a),
	.datab(ALU_op_b),
	.ALUctr(ALUctr),
	.less(less),
	.zero(zero),
	.aluresult(alu_result)
);

//跳转逻辑
wire PCAsrc, PCBsrc;
jump_ctrl my_jump_ctrl(
    .branch(branch),
    .less(less),
    .zero(zero),
    .PCAsrc(PCAsrc),
    .PCBsrc(PCBsrc)
);

//更新PC
wire [31:0] pc_adder_op1, pc_adder_op2;
assign pc_adder_op1 = (PCAsrc == 1'b0) ? 32'd4 : imm;
assign pc_adder_op2 = (PCBsrc == 1'b1) ? register_a : now_pc;
assign next_pc = pc_adder_op1 + pc_adder_op2;
always @(negedge clock) begin
	if(reset == 1'b1)
		now_pc <= 32'b0;
	else
		now_pc <= next_pc;
end

assign imemclk = ~clock;//指令时钟反向！
assign dmemaddr = alu_result;
assign dmemdatain = register_b;
assign dmemrdclk = clock;
assign dmemwrclk = ~clock;//写也是反向！
assign dmemop = MemOp;
assign dmemwe = MemWr;
assign dbgdata = now_pc;
assign imemaddr = (reset == 1'b1) ? 32'b0: next_pc;

assign indata = MemtoReg ? dmemdataout : alu_result;


endmodule


module ext_imm (
	input [31:0] instr,
	input [2:0] ExtOp,
	output [31:0] imm
);
	wire [31:0] temp[4:0];
	assign temp[0] = {{20{instr[31]}}, instr[31:20]};
	assign temp[1] = {instr[31:12], 12'b0};
	assign temp[2] = {{20{instr[31]}}, instr[31:25], instr[11:7]};
	assign temp[3] = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};
	assign temp[4] = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};

	assign imm = temp[ExtOp];

endmodule


module control (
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
    assign RegWr = (op[6:2] != 5'b11000) & (op[6:2] != 5'b01000);
    assign MemtoReg = (op[6:2] == 5'b00000);
    assign MemWr = (op[6:2] == 5'b01000);

    assign MemOP[0] = (op[6:2] == 5'b00000 & (func3 == 3'b001 | func3 == 3'b101)) | (op[6:2] == 5'b01000 & func3 == 3'b001);
    assign MemOP[1] = (func3 == 3'b010) & ((op[6:2] == 5'b00000) | (op[6:2] == 5'b01000)); 
    assign MemOP[2] = (op[6:2] == 5'b00000) & (func3 == 3'b100 | func3 == 3'b101);

    assign ExtOP[2] = (op[6:2] == 5'b11011);
    assign ExtOP[1] = (op[6:2] == 5'b11000) | (op[6:2] == 5'b01000);
    assign ExtOP[0] = (op[6:2] == 5'b01101) | (op[6:2] == 5'b00101) | (op[6:2] == 5'b11000);
    
    assign Branch[2] = op[6:2] == 5'b11000;
    assign Branch[1] = (op[6:2] == 5'b11001) | (op[6:2] == 5'b11000 & (func3 == 3'b100 | func3 == 3'b101 | func3 == 3'b110 | func3 == 3'b111));
    assign Branch[0] = (op[6:2] == 5'b11011) | (op[6:2] == 5'b11000 & (func3 == 3'b001 | func3 ==3'b101 | func3 == 3'b111));

    assign ALUAsrc = (op[6:2] == 5'b00101 | op[6:2] == 5'b11011 | op[6:2] == 5'b11001);
    assign ALUBsrc[0] = (op[6:2] == 5'b00000 | op[6:2] == 5'b01000 | op[6:2] == 5'b01101 | op[6:2] == 5'b00101 | op [6:2] == 5'b00100);
    assign ALUBsrc[1] = (op[6:2] == 5'b11011 | op[6:2] == 5'b11001);
    
    wire aluctr3_00100, aluctr3_01100, aluctr3_11000; //aluctr第3位中可能是1的op[6:2]
    assign aluctr3_00100 = (func3 == 3'b011) | (func3 == 3'b101 & func7[5] == 1'b1) ;
    assign aluctr3_01100 = (func3 == 3'b000 & func7[5] == 1'b1) | (func3 == 3'b101 & func7[5] == 1'b1) | (func3 == 3'b011 & func7[5] == 1'b0);
    assign aluctr3_11000 = (func3 == 3'b110) | (func3 == 3'b111);
    assign ALUctr[3] = (op[6:2] == 5'b00100 & aluctr3_00100 ) | (op[6:2] == 5'b01100 & aluctr3_01100) | (op[6:2] == 5'b11000 & aluctr3_11000);

    wire aluctr2_00100, aluctr2_01100;
    assign aluctr2_00100 = (func3 == 3'b101) | (func3 == 3'b100) | (func3 == 3'b110) | (func3 == 3'b111);
    assign aluctr2_01100 = (func3 == 3'b101) | (func3 == 3'b100 & func7[5] == 1'b0) | (func3 == 3'b110 & func7[5] == 1'b0) | (func3 == 3'b111 & func7[5] == 1'b0);
    assign ALUctr[2] = (op[6:2] == 5'b00100 & aluctr2_00100) | (op[6:2] == 5'b01100 & aluctr2_01100);

    wire aluctr1_00100, aluctr1_01100;
    assign aluctr1_00100 = (func3 == 3'b010) | (func3 == 3'b011) | (func3 == 3'b110) | (func3 == 3'b111);
    assign aluctr1_01100 = (func3 == 3'b010 & func7[5] == 1'b0) | (func3 == 3'b011 & func7[5] == 1'b0) | (func3 == 3'b110 & func7[5] == 1'b0) | (func3 == 3'b111 & func7[5] == 1'b0);
    assign ALUctr[1] = (op[6:2] == 5'b01101) | (op[6:2] == 5'b00100 & aluctr1_00100) | (op[6:2] == 5'b01100 & aluctr1_01100) | (op[6:2] == 5'b11000);

    wire aluctr0_00100, aluctr0_01100;
    assign aluctr0_00100 = (func3 == 3'b111) | (func3 == 3'b101) | (func3 == 3'b001 & func7[5] == 1'b0);
    assign aluctr0_01100 = (func3 == 3'b001 & func7[5] == 1'b0) | (func3 == 3'b101) | (func3 == 3'b111 & func7[5] == 1'b0);
    assign ALUctr[0] = (op[6:2] == 5'b01101) | (op[6:2] == 5'b00100 & aluctr0_00100) | (op[6:2] == 5'b01100 & aluctr0_01100);
endmodule

module jump_ctrl (
    input [2:0] branch,
    input less,
    input zero,
    output PCAsrc,
    output PCBsrc
);
    assign PCAsrc = (branch == 3'b001) | (branch == 3'b010) | (branch == 3'b100 & zero) | (branch == 3'b101 & (~zero)) | (branch == 3'b110 & less) | (branch == 3'b111 & (~less));
    assign PCBsrc = (branch == 3'b010);
endmodule


module alu(
	input [31:0] dataa,
	input [31:0] datab,
	input [3:0]  ALUctr,
	output less,
	output zero,
	output reg [31:0] aluresult
    );


wire al, lr, us, add_or_sub;
alu_ctr my_alu_ctr(   .ALUctr(ALUctr),
                        .al(al),
                        .lr(lr),
                        .us(us),
                        .add_or_sub(add_or_sub)
);

wire cf, of;
wire [31:0] adder_re, cmp_re, shf_re, or_re, and_re, xor_re;
assign or_re = dataa | datab;
assign and_re = dataa & datab;
assign xor_re = dataa ^ datab;
assign cmp_re = us==1? (of^adder_re[31])&(|adder_re) : cf;

//桶形移位器
barrel myba(
            .indata(dataa),
            .shamt(datab[4:0]),
            .lr(lr),
            .al(al),
            .outdata(shf_re)
);

//单独的加法器
adder myadder(  .A(dataa),
                .B(datab),
                .subctr(add_or_sub),
                .F(adder_re),
                .cf(cf),
                .of(of)
);
assign less = cmp_re[0];
assign zero = ALUctr[2:0]==3'b010 ?~(|adder_re):~(|aluresult);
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
        default: aluresult = 0;
    endcase

end

endmodule

module adder(A,B,subctr,F,cf,of);
input [31:0]A;
input [31:0]B;
input subctr;
output [31:0]F;
output cf,of;
wire temp_cf;
wire [31:0]temp;
assign temp=({32{subctr}}^B);//如果subctr为0 结果仍为B 如果为1 则相当于取反操作
assign {temp_cf,F}=A+temp+subctr;
assign cf=temp_cf^subctr;
assign of=(A[31]==temp[31])&&(A[31]!=F[31]);
endmodule


module alu_ctr (
    input [3:0] ALUctr,
    output al,
    output lr,
    output us,
    output add_or_sub
);
    assign al = ALUctr==4'b1101;
    assign lr = ALUctr[2:0]==3'b001;
    assign us = ALUctr==4'b0010;//为1时时带符号
    assign add_or_sub = ALUctr!=4'b0000;//为1时做减法
endmodule

module barrel(input [31:0] indata,
			  input [4:0] shamt,
			  input lr, //为1时左移，为0时右移
              input al, //为1时算术移位，为0时逻辑移位
			  output reg [31:0] outdata);

reg [31:0] temp[4:0];
always @(*) begin
    if(shamt[0]==0)
        temp[0]=indata;
    else
    begin
        case ({lr,al})
            2'b00:temp[0]={1'b0,indata[31:1]};//right logic 
            2'b01:temp[0]={indata[31],indata[31:1]};//right al
            2'b10:temp[0]={indata[30:0],1'b0};//left logic
            2'b11:temp[0]={indata[30:0],1'b0};//left al 
        endcase
    end

    if(shamt[1]==0)
        temp[1]=temp[0];
    else
    begin
        case ({lr,al})
            2'b00:temp[1]={2'b0,temp[0][31:2]};//right logic 
            2'b01:temp[1]={{2{temp[0][31]}},temp[0][31:2]};//right al
            2'b10:temp[1]={temp[0][29:0],2'b0};//left logic
            2'b11:temp[1]={temp[0][29:0],2'b0};//left al 
        endcase
    end
    
    if(shamt[2]==0)
        temp[2]=temp[1];
    else
    begin
        case ({lr,al})
            2'b00:temp[2]={4'b0,temp[1][31:4]};
            2'b01:temp[2]={{4{temp[1][31]}},temp[1][31:4]};
            2'b10:temp[2]={temp[1][27:0],4'b0};
            2'b11:temp[2]={temp[1][27:0],4'b0};
        endcase
    end

    if(shamt[3]==0)
        temp[3]=temp[2];
    else
    begin
        case ({lr,al})
            2'b00:temp[3]={8'b0,temp[2][31:8]};
            2'b01:temp[3]={{8{temp[2][31]}},temp[2][31:8]};
            2'b10:temp[3]={temp[2][23:0],8'b0};
            2'b11:temp[3]={temp[2][23:0],8'b0};
        endcase 
    end

    if(shamt[4]==0)
        temp[4]=temp[3];
    else
    begin
        case ({lr,al})
            2'b00:temp[4]={16'b0,temp[3][31:16]};
            2'b01:temp[4]={{16{temp[3][31]}},temp[3][31:16]};
            2'b10:temp[4]={temp[3][15:0],16'b0};
            2'b11:temp[4]={temp[3][15:0],16'b0};
        endcase
    end
    outdata=temp[4];
end
endmodule

module myreg (
    input wr,clk,
	input [4:0] wraddr,
	input [31:0] indata,
	input [4:0] readdr_a,
	input [4:0] readdr_b,
	output [31:0] outdata_a,
	output [31:0] outdata_b
);
integer i;
reg [31:0] regs[31:0];
initial begin
	for (i = 0; i<32 ; i = i + 1)
		regs[i] = 32'b0;
end

always @(negedge clk) begin	
    if(wr == 1'b1 & wraddr != 5'b0)
        regs[wraddr] <= indata;
end
assign outdata_a = regs[readdr_a];
assign outdata_b = regs[readdr_b];
endmodule




