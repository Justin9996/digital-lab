# 数字逻辑与计算机组成实验

> 南京大学 数字逻辑 / 计算机组成课程实验 pa1 – pa12，使用 Verilog HDL 实现。

## 背景与问题

从最基本的门电路出发，逐级构建出组合逻辑、时序逻辑，最终完成一个可运行的处理器部件。

## 我做了什么

完成 pa1 – pa12 全部实验：

| 实验 | 内容 |
|---|---|
| pa1 | 实验一 |
| pa2 | 加法器与 ALU |
| pa3 | 计数器和时钟 |
| pa4 | 寄存器组及存储器 |
| pa5 | 移位寄存器及桶形移位器 |
| pa6 | 状态机及键盘输入 |
| pa7 | VGA 接口控制器实现 |
| pa8 | CPU 数据通路 |
| pa9 | RV32I 单周期 CPU |
| pa10 | RV32I 五级流水线 CPU |
| pa11 | 字符交互界面设计 |
| pa12 | 大实验：计算机系统 |

从组合逻辑（加法器、ALU）到时序逻辑（寄存器组、移位寄存器、状态机），再到完整的 RV32I 单周期与五级流水线 CPU，全部使用 Verilog HDL 实现并通过仿真验证。

## 最终成果

在NexysA7-100T开发板的FPGA上实现一个简单的计算机系统，能够运行简单的指令，并处理一定量的输入输出。在所有功能开发完毕后，完成基本的terminal功能，即键盘输入命令，并在显示器上输出结果。
<img width="1280" height="1706" alt="微信图片_20261204160150_505_16" src="https://github.com/user-attachments/assets/270fd5da-06b2-4bb3-9f49-a232b8799329" />
<img width="2796" height="2098" alt="微信图片_20261204160149_504_16" src="https://github.com/user-attachments/assets/5384d349-efa1-4014-802c-10873fc4a6ac" />
<img width="2796" height="2098" alt="微信图片_20261204160148_503_16" src="https://github.com/user-attachments/assets/afa5923e-16b2-4ce5-9387-5da57e143276" />

如图所示，代码烧写入开发板后能够在显示屏上对简单的命令做出回应，如hello world!等
