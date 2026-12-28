`timescale 1ns / 1ps
// Self-checking instruction tests for the 3-stage RISC-V core.
// Each test loads a short program, runs it from reset, and checks registers.
module tb_core_tests;

reg clk = 0, reset = 0;
always #5 clk = ~clk;

wire [31:0] iaddr, instr, raddr, rdata, waddr, wdata, pc;
wire re, we, iready, exception;
wire [3:0] wbyte;

pipe DUT (
	.clk(clk), .reset(reset), .stall(1'b0), .exception(exception), .pc_out(pc),
	.inst_mem_is_valid(1'b1), .inst_mem_read_data(instr),
	.dmem_read_data_temp(rdata), .dmem_write_valid(1'b1), .dmem_read_valid(1'b1),
	.dmem_read_ready(re), .dmem_read_address(raddr),
	.dmem_write_ready(we), .dmem_write_address(waddr),
	.dmem_write_data(wdata), .dmem_write_byte(wbyte),
	.inst_mem_is_ready(iready), .inst_mem_address(iaddr)
);
instr_mem IMEM (.clk(clk), .pc(iaddr), .instr(instr));
data_mem DMEM (.clk(clk), .re(re), .raddr(raddr), .rdata(rdata),
	.we(we), .waddr(waddr), .wdata(wdata), .wstrb(wbyte));

integer i, n, ok, passed, total;

task start;  // hold reset and clear both memories
	begin
		reset = 0; n = 0; ok = 1;
		for (i = 0; i < 1024; i = i + 1) begin
			IMEM.imem[i] = 32'h00000013;  // NOP
			DMEM.dmem[i] = 32'h0;
		end
	end
endtask

task put(input [31:0] word);  // next instruction
	begin IMEM.imem[n] = word; n = n + 1; end
endtask

task run;
	begin repeat (3) @(negedge clk); reset = 1; repeat (60) @(negedge clk); end
endtask

task check(input [4:0] r, input [31:0] want);
	if (DUT.regs[r] !== want) begin
		ok = 0;
		$display("       x%0d = %h, expected %h", r, DUT.regs[r], want);
	end
endtask

task finish_test(input [8*48-1:0] name);
	begin
		total = total + 1;
		if (ok) passed = passed + 1;
		$display("%s  %0s", ok ? "PASS" : "FAIL", name);
	end
endtask

initial begin
	passed = 0; total = 0;

	start;
	put(32'h00500093);
	run;
	check(1, 32'h00000005);
	finish_test("ADDI, no dependency");

	start;
	put(32'h00500093);
	put(32'h00700113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h002081b3);
	run;
	check(3, 32'h0000000c);
	finish_test("ADD, registers already written");

	start;
	put(32'h00500093);
	put(32'h00700113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h402081b3);
	run;
	check(3, 32'hfffffffe);
	finish_test("SUB, registers already written");

	start;
	put(32'h00700113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00500093);
	put(32'h002081b3);
	run;
	check(3, 32'h0000000c);
	finish_test("Forward to rs1");

	start;
	put(32'h00500093);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00700113);
	put(32'h002081b3);
	run;
	check(3, 32'h0000000c);
	finish_test("Forward to rs2");

	start;
	put(32'h00500093);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h000081b3);
	run;
	check(3, 32'h00000005);
	finish_test("x0 as second operand");

	start;
	put(32'hff000093);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0020d193);
	run;
	check(3, 32'h3ffffffc);
	finish_test("SRL of negative");

	start;
	put(32'hff000093);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h4020d193);
	run;
	check(3, 32'hfffffffc);
	finish_test("SRAI of a negative number");

	start;
	put(32'h00100093);
	put(32'h02100113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h002091b3);
	run;
	check(3, 32'h00000002);
	finish_test("SLL by register, amount 33");

	start;
	put(32'hfff00093);
	put(32'h00100113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0020a1b3);
	put(32'h0020b233);
	run;
	check(3, 32'h00000001);
	check(4, 32'h00000000);
	finish_test("SLT / SLTU");

	start;
	put(32'h00c00093);
	put(32'h00a00113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0020c1b3);
	put(32'h0020e233);
	put(32'h0020f2b3);
	run;
	check(3, 32'h00000006);
	check(4, 32'h0000000e);
	check(5, 32'h00000008);
	finish_test("XOR OR AND");

	start;
	put(32'h123451b7);
	run;
	check(3, 32'h12345000);
	finish_test("LUI");

	start;
	put(32'h04000093);
	put(32'h04d00113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0020a023);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0000a183);
	run;
	check(3, 32'h0000004d);
	finish_test("SW then LW, NOPs around");

	start;
	put(32'h04000093);
	put(32'h04d00113);
	put(32'h00900213);
	put(32'h08000293);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0020a023);
	put(32'h00428333);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0000a183);
	run;
	check(3, 32'h0000004d);
	finish_test("SW followed by unrelated ADD");

	start;
	put(32'h04000093);
	put(32'h04d00113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0020a023);
	put(32'h0000a183);
	run;
	check(3, 32'h0000004d);
	finish_test("SW then LW back to back");

	start;
	put(32'h04000093);
	put(32'h04d00113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0020a023);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0000a183);
	put(32'h00118233);
	run;
	check(4, 32'h0000008d);
	finish_test("Load then use");

	start;
	put(32'h04000093);
	put(32'h0ab00113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h002080a3);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0010c183);
	run;
	check(3, 32'h000000ab);
	finish_test("SB / LBU");

	start;
	put(32'h00500093);
	put(32'h00500113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00208663);
	put(32'h00100193);
	put(32'h00100213);
	put(32'h00100293);
	run;
	check(3, 32'h00000000);
	check(4, 32'h00000000);
	check(5, 32'h00000001);
	finish_test("BEQ taken, skips 2");

	start;
	put(32'h00500093);
	put(32'h00500113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00209663);
	put(32'h00100193);
	put(32'h00100213);
	put(32'h00100293);
	run;
	check(3, 32'h00000001);
	check(4, 32'h00000001);
	check(5, 32'h00000001);
	finish_test("BNE not taken");

	start;
	put(32'h00c000ef);
	put(32'h00100193);
	put(32'h00100213);
	put(32'h00100293);
	run;
	check(1, 32'h00000004);
	check(3, 32'h00000000);
	check(4, 32'h00000000);
	check(5, 32'h00000001);
	finish_test("JAL");

	start;
	put(32'hff000093);
	put(32'h00200113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h4020d1b3);
	run;
	check(3, 32'hfffffffc);
	finish_test("SRA of negative by register");

	start;
	put(32'h04000093);
	put(32'h04d00113);
	put(32'h00900213);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0020a023);
	put(32'h0040a223);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0000a183);
	put(32'h0040a283);
	run;
	check(3, 32'h0000004d);
	check(5, 32'h00000009);
	finish_test("Two stores in a row");

	start;
	put(32'h04000093);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h03700113);
	put(32'h0020a023);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0000a183);
	run;
	check(3, 32'h00000037);
	finish_test("SW of a value just computed");

	start;
	put(32'h04000093);
	put(32'h04d00113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0020a023);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0000a183);
	put(32'h00308233);
	run;
	check(4, 32'h0000008d);
	finish_test("Load then use as rs2");

	start;
	put(32'h00500093);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00500113);
	put(32'h00208663);
	put(32'h00100193);
	put(32'h00100213);
	put(32'h00100293);
	run;
	check(3, 32'h00000000);
	check(5, 32'h00000001);
	finish_test("Branch on a value just computed");

	start;
	put(32'h04000093);
	put(32'h04d00113);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000663);
	put(32'h0020a023);
	put(32'h0020a023);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h00000013);
	put(32'h0000a183);
	run;
	check(3, 32'h00000000);
	finish_test("Store in branch shadow is cancelled");

	start;
	put(32'h00000013);
	put(32'h00001197);
	run;
	if (exception) begin ok = 0; $display("       exception was raised"); end
	check(3, 32'h00001004);
	finish_test("AUIPC");

	start;
	put(32'h00500093);
	put(32'h0ff0000f);
	put(32'h00700193);
	run;
	if (exception) begin ok = 0; $display("       exception was raised"); end
	check(1, 32'h00000005);
	check(3, 32'h00000007);
	finish_test("FENCE as NOP");

	$display("%0d of %0d tests passed", passed, total);
	$finish;
end
endmodule
