module main(
input clk,
input rst,
output reg[2:0] rgb_led,
input key,

//主机从机通过FPGA内部连线, output暴露IO用于接逻辑分析仪测试
output wire spi_clk,
output wire spi_miso,
output wire spi_mosi
);






//cs脚用于复位移位数据计数器
reg spi_cs_n;//方便测试内部使能CS

//从机
SPI_Slave #(1) spi_slave(
    .i_Rst_L(rst),
    .i_Clk(clk),
    .o_RX_DV(rx_flag),
    .o_RX_Byte(rx_byte),
    .i_TX_DV(tx_flag),
    .i_TX_Byte(tx_byte),
    .i_SPI_Clk(spi_clk_master),
    .o_SPI_MISO(spi_miso),
    .i_SPI_MOSI(spi_mosi),
    .i_SPI_CS_n(spi_cs_n)
);

reg[7:0] tx_byte;

reg[7:0] tx_buf_slave[6];
reg[7:0] tx_buf_count_slave;
reg[7:0] tx_buf_en_slave;
reg tx_flag;
wire rx_flag;
wire [7:0] rx_byte;
//从机接收的数据
localparam DATA_LEN=6; //字节数

reg [8*(DATA_LEN)-1:0] rx_data_fifo; //接收DATA_LEN个字节
wire [7:0] spi_rx_data[DATA_LEN]; 

genvar i;
generate
    for (i = 0; i < DATA_LEN; i = i + 1) begin : gen_spi_rx_data
        assign spi_rx_data[i] = rx_data_fifo[i*8 +: 8];  
    end
endgenerate

//从机发送的数据，SPI协议从机发数据需要主机触发时钟。
reg [7:0] spi_tx_data[DATA_LEN];//


always @(posedge clk or negedge rst) begin

    if (!rst) begin
        tx_byte<=8'h00;
        rgb_led<='b000;
        tx_byte<='h00;
        tx_flag<=1'b1;
        spi_cs_n<=1'b1;
        tx_buf_slave[0]<=8'hAA;
        tx_buf_slave[1]<=8'hBB;
        tx_buf_slave[2]<=8'hCC;
        tx_buf_slave[3]<=8'hDD;
        tx_buf_slave[4]<=8'hEE;
        tx_buf_slave[5]<=8'hFF;
        tx_buf_count_slave<=0;
        tx_buf_en_slave<=1'b0;
    end else begin
        
        if(spi_cs_n)begin
            spi_cs_n<=1'b0;
        end


        if(tx_flag) begin
            tx_flag<=1'b0;
        end

        //从主机接收数据
        //o_RX_DV为1时，表示接收数据有效，o_RX_Byte为接收到的数据。
        if(rx_flag) begin
            rx_data_fifo <= rx_data_fifo<<8 | rx_byte; //接收数据，移位缓存,实现FIFO。
            if(tx_buf_en_slave) begin
                tx_buf_count_slave<=tx_buf_count_slave<5?tx_buf_count_slave+1:0;
                tx_byte<=tx_buf_slave[tx_buf_count_slave];
                if(tx_flag==0)begin
                    tx_flag<=1'b1;
                end
                if(tx_buf_count_slave==5)begin
                    tx_buf_en_slave<=0;
                end
            end
   
        end


        

        if(spi_rx_data[5]=='hAA&&spi_rx_data[4]=='hBB&&spi_rx_data[3]=='hCC&&spi_rx_data[2]=='hDD&&spi_rx_data[1]=='hEE&&spi_rx_data[0]=='hFF) begin
               rgb_led<=~rgb_led;
               rx_data_fifo<='h00;
               tx_buf_en_slave<=1'b1;
               tx_buf_count_slave<=tx_buf_count_slave<5?tx_buf_count_slave+1:0;
               tx_byte<=tx_buf_slave[tx_buf_count_slave];
               if(tx_flag==0)begin
                    tx_flag<=1'b1;
               end
        end

    end

end







//主机
assign spi_clk=spi_clk_master;

reg tx_dv_master;
reg [7:0] tx_byte_master;
wire tx_ready_master;
wire rx_dv_master;
wire [7:0] rx_byte_master;
wire spi_clk_master;
SPI_Master #(1,50) spi_master(
    .i_Rst_L(rst),
    .i_Clk(clk),
    .i_TX_Byte(tx_byte_master),
    .i_TX_DV(tx_dv_master),
    .o_TX_Ready(tx_ready_master),
    .o_RX_DV(rx_dv_master),
    .o_RX_Byte(rx_byte_master),
    .o_SPI_Clk(spi_clk_master),
    .i_SPI_MISO(spi_miso),
    .o_SPI_MOSI(spi_mosi)
);

reg key_flag;

reg [7:0] tx_buf_master[6];
reg [7:0] tx_buf_count_master;
always @(posedge clk or negedge rst) begin
    if (!rst) begin
        tx_dv_master<=1'b0;
        tx_byte_master<=8'h00;
        key_flag<=1'b0;
        tx_buf_master[0]<= 8'hAA;
        tx_buf_master[1]<= 8'hBB;
        tx_buf_master[2]<= 8'hCC;
        tx_buf_master[3]<= 8'hDD;
        tx_buf_master[4]<= 8'hEE;
        tx_buf_master[5]<= 8'hFF;
        tx_buf_count_master<=0;

    end else begin
        if(!key&&key_flag==0) begin
            key_flag<=1'b1;
        end
 
        if(tx_dv_master) begin
            tx_dv_master<='h00;
        end

        if(tx_ready_master)begin
            if(key_flag&&tx_dv_master==0)begin
                
                tx_buf_count_master<=tx_buf_count_master<5?tx_buf_count_master+1:0;
                tx_byte_master<=tx_buf_master[tx_buf_count_master];
                tx_dv_master<=1'b1; 
                if(tx_buf_count_master==5)begin
                    key_flag<=1'b0;
                end
            end
        end



    end
end






endmodule