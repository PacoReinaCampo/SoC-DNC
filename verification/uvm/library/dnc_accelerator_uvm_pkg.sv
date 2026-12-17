`timescale 1ns/1ps
`include "uvm_macros.svh"

package dnc_accelerator_uvm_pkg;
  import uvm_pkg::*;
  import dnc_accelerator_vectors::*;

  class dnc_item extends uvm_sequence_item;
    `uvm_object_utils(dnc_item)
    vector_t stimulus;

    function new(string name = "dnc_item");
      super.new(name);
    endfunction
  endclass

  class dnc_sequence extends uvm_sequence #(dnc_item);
    `uvm_object_utils(dnc_sequence)
    vector_t vectors[$];
    int tolerance;

    function new(string name = "dnc_sequence");
      super.new(name);
    endfunction

    task body();
      dnc_item item;
      foreach (vectors[i]) begin
        item = dnc_item::type_id::create("item");
        start_item(item);
        item.stimulus = vectors[i];
        finish_item(item);
      end
    endtask
  endclass

  class dnc_driver extends uvm_driver #(dnc_item);
    `uvm_component_utils(dnc_driver)
    virtual dnc_accelerator_if vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      dnc_item item;
      forever begin
        seq_item_port.get_next_item(item);
        vif.present(item.stimulus);
        vif.retire();
        seq_item_port.item_done();
      end
    endtask
  endclass

  // Observe completions independently of the sequencer and driver.
  class dnc_monitor extends uvm_monitor;
    `uvm_component_utils(dnc_monitor)
    virtual dnc_accelerator_if vif;
    uvm_analysis_port #(sample_t) samples;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      samples = new("samples", this);
    endfunction

    task run_phase(uvm_phase phase);
      forever begin
        @(negedge vif.clk);
        if (vif.rst_n && vif.ready) samples.write(vif.sampled);
      end
    endtask
  endclass

  class dnc_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(dnc_scoreboard)
    uvm_analysis_imp #(sample_t, dnc_scoreboard) observed;
    vector_t expected[$];
    int tolerance;
    int checked = 0;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      observed = new("observed", this);
    endfunction

    function void write(sample_t actual);
      if (checked >= expected.size())
        `uvm_fatal("DNC", "Unexpected completion")
      check_sample(checked, expected[checked], actual, tolerance);
      checked++;
    endfunction
  endclass

  class dnc_accelerator_test extends uvm_test;
    `uvm_component_utils(dnc_accelerator_test)
    uvm_sequencer #(dnc_item) sequencer;
    dnc_driver driver;
    dnc_monitor monitor;
    dnc_scoreboard scoreboard;
    dnc_sequence seq;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      sequencer = new("sequencer", this);
      driver = dnc_driver::type_id::create("driver", this);
      monitor = dnc_monitor::type_id::create("monitor", this);
      scoreboard = dnc_scoreboard::type_id::create("scoreboard", this);
      if (!uvm_config_db#(virtual dnc_accelerator_if)::get(this, "", "vif", driver.vif))
        `uvm_fatal("DNC", "Missing virtual interface")
      if (!uvm_config_db#(dnc_sequence)::get(this, "", "seq", seq))
        `uvm_fatal("DNC", "Missing sequence")
    endfunction

    function void connect_phase(uvm_phase phase);
      driver.seq_item_port.connect(sequencer.seq_item_export);
      monitor.vif = driver.vif;
      scoreboard.expected = seq.vectors;
      scoreboard.tolerance = seq.tolerance;
      monitor.samples.connect(scoreboard.observed);
    endfunction

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      driver.vif.reset_dut();
      seq.start(sequencer);
      if (scoreboard.checked == 0 || scoreboard.checked != seq.vectors.size())
        `uvm_fatal("DNC", "Incomplete scoreboard")
      `uvm_info("DNC", $sformatf("PASS %0d vectors", scoreboard.checked), UVM_LOW)
      phase.drop_objection(this);
    endtask
  endclass
endpackage
