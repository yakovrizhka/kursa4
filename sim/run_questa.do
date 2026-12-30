# run_questa.do
onbreak {resume}

vlib work
vmap work work

# kompilyasiya ([poryadok vazhen]: LUT - channel - top - tb)
vlog -sv ../rtl/sin_lut.sv
vlog -sv ../rtl/dds_channel.sv
vlog -sv ../rtl/dds_top.sv
vlog -sv tb_dds.sv

# zapusk
vsim -c -voptargs=+acc work.tb_dds -do "run -all; quit"

# otkryt volny (interaktivno)
# vsim -novopt work.tb_dds
# add wave -r /*
# run -all