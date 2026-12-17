library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Shared transactions for the procedures, types and OSVVM suites.
package dnc_accelerator_vectors is
  subtype word_t is std_logic_vector(63 downto 0);
  type request_t is record
    op : std_logic;
    a, b : word_t;
  end record;
  type sample_t is record
    result : word_t;
    flag : std_logic;
  end record;
  type vector_t is record
    request : request_t;
    expected : sample_t;
  end record;
  type vector_array_t is array (natural range <>) of vector_t;
  constant idle : request_t := ('0', (others => '0'), (others => '0'));

  function dnc_steps(halfword : boolean) return vector_array_t;
  procedure retire(signal clk, ready : in std_logic);
  procedure check_sample(index : natural; expected, actual : sample_t; tolerance : natural);
  procedure transact(signal clk : in std_logic; signal start : out std_logic;
                     signal ready : in std_logic; signal request : out request_t;
                     constant stimulus : request_t);
end package;

package body dnc_accelerator_vectors is

  -- One DNC frame. X=N=W=L=R=1, Y=2. All inputs are zero except Q=[1,-1].
  -- Thus H=sigmoid(0)=0.5 and the two indexed outputs must be +0.5 and -0.5.
  -- Initialize the nine binary64 registers before pushing W/K/U, then the rest.
  function write_reg(addr, data : word_t; error : std_logic) return vector_t is
  begin
    return (('1', addr, data), (x"0000000000000000", error));
  end function;

  function read_reg(addr, data : word_t; error : std_logic) return vector_t is
  begin
    return (('0', addr, x"0000000000000000"), (data, error));
  end function;

  function dnc_steps(halfword : boolean) return vector_array_t is
    variable steps : vector_array_t(0 to 73);
    variable words, stride, count : natural;
    variable data : word_t;
  begin
    if halfword then
      words := 36;
      stride := 2;
      count := 38;
    else
      words := 18;
      stride := 4;
      count := 33;
    end if;
    for i in 0 to words-1 loop
      data := (others => '0');
      if i = words-1 then
        if halfword then data := x"0000000000003FF0";
        else data := x"000000003FF00000"; end if;
      end if;
      steps(i) := (('1', std_logic_vector(to_unsigned(48 + i*stride, 64)), data), (x"0000000000000000", '0'));
    end loop;
    if not halfword then
      -- Reject a zero dimension and verify the engine stayed idle.
      steps(words + 0) := write_reg(x"0000000000000014", x"0000000000000000", '0');
      steps(words + 1) := write_reg(x"0000000000000008", x"0000000000000005", '1');
      steps(words + 2) := read_reg(x"000000000000000C", x"0000000000000000", '0');
      steps(words + 3) := write_reg(x"0000000000000014", x"0000000000111121", '0');
      steps(words + 4) := write_reg(x"0000000000000008", x"0000000000000005", '0');
      -- Split the pending requests and send six V and D samples.
      steps(words + 5) := read_reg(x"000000000000001C", x"00000000000001FF", '0');
      steps(words + 6) := write_reg(x"0000000000000018", x"0000000000000007", '0');
      steps(words + 7) := read_reg(x"000000000000001C", x"00000000000001F8", '0');
      steps(words + 8) := write_reg(x"0000000000000018", x"00000000000001F8", '0');
      steps(words + 9) := read_reg(x"000000000000001C", x"0000000000000198", '0');
      steps(words + 10) := write_reg(x"0000000000000074", x"00000000BFF00000", '0');
      steps(words + 11) := write_reg(x"0000000000000018", x"0000000000000198", '0');
      steps(words + 12) := read_reg(x"000000000000001C", x"0000000000000018", '0');
      steps(words + 13) := write_reg(x"0000000000000018", x"0000000000000018", '0');
      steps(words + 14) := read_reg(x"000000000000001C", x"0000000000000018", '0');
      steps(words + 15) := write_reg(x"0000000000000018", x"0000000000000018", '0');
      steps(words + 16) := read_reg(x"000000000000001C", x"0000000000000018", '0');
      steps(words + 17) := write_reg(x"0000000000000018", x"0000000000000018", '0');
      steps(words + 18) := read_reg(x"000000000000001C", x"0000000000000018", '0');
      steps(words + 19) := write_reg(x"0000000000000018", x"0000000000000018", '0');
      steps(words + 20) := read_reg(x"000000000000001C", x"0000000000000000", '0');
      -- Bit 63 defers status sampling until IRQ. Check the last result first.
      steps(words + 21) := read_reg(x"800000000000000C", x"0000000000000005", '0');
      steps(words + 22) := read_reg(x"0000000000000024", x"0000000000000201", '0');
      steps(words + 23) := read_reg(x"0000000000000028", x"0000000000000000", '0');
      steps(words + 24) := read_reg(x"000000000000002C", x"00000000BFE00000", '0');
      -- An out-of-range index must leave the previous selection unchanged.
      steps(words + 25) := write_reg(x"0000000000000024", x"0000000000000002", '1');
      steps(words + 26) := read_reg(x"0000000000000024", x"0000000000000201", '0');
      steps(words + 27) := write_reg(x"0000000000000024", x"0000000000000000", '0');
      steps(words + 28) := read_reg(x"0000000000000024", x"0000000000000200", '0');
      steps(words + 29) := read_reg(x"0000000000000028", x"0000000000000000", '0');
      steps(words + 30) := read_reg(x"000000000000002C", x"000000003FE00000", '0');
      steps(words + 31) := write_reg(x"0000000000000008", x"0000000000000008", '0');
      steps(words + 32) := read_reg(x"000000000000000C", x"0000000000000000", '0');
    else
      -- Reject a zero dimension and verify the engine stayed idle.
      steps(words + 0) := write_reg(x"0000000000000014", x"0000000000000000", '0');
      steps(words + 1) := write_reg(x"0000000000000008", x"0000000000000005", '0');
      steps(words + 2) := read_reg(x"000000000000000C", x"0000000000000000", '0');
      steps(words + 3) := write_reg(x"0000000000000014", x"0000000000001121", '0');
      steps(words + 4) := write_reg(x"0000000000000016", x"0000000000000011", '0');
      -- Split the pending requests and send six V and D samples.
      steps(words + 5) := write_reg(x"0000000000000008", x"0000000000000005", '0');
      steps(words + 6) := read_reg(x"000000000000001C", x"00000000000001FF", '0');
      steps(words + 7) := write_reg(x"0000000000000018", x"0000000000000007", '0');
      steps(words + 8) := read_reg(x"000000000000001C", x"00000000000001F8", '0');
      steps(words + 9) := write_reg(x"0000000000000018", x"00000000000001F8", '0');
      steps(words + 10) := read_reg(x"000000000000001C", x"0000000000000198", '0');
      steps(words + 11) := write_reg(x"0000000000000076", x"000000000000BFF0", '0');
      steps(words + 12) := write_reg(x"0000000000000018", x"0000000000000198", '0');
      steps(words + 13) := read_reg(x"000000000000001C", x"0000000000000018", '0');
      steps(words + 14) := write_reg(x"0000000000000018", x"0000000000000018", '0');
      steps(words + 15) := read_reg(x"000000000000001C", x"0000000000000018", '0');
      steps(words + 16) := write_reg(x"0000000000000018", x"0000000000000018", '0');
      steps(words + 17) := read_reg(x"000000000000001C", x"0000000000000018", '0');
      steps(words + 18) := write_reg(x"0000000000000018", x"0000000000000018", '0');
      steps(words + 19) := read_reg(x"000000000000001C", x"0000000000000018", '0');
      steps(words + 20) := write_reg(x"0000000000000018", x"0000000000000018", '0');
      steps(words + 21) := read_reg(x"000000000000001C", x"0000000000000000", '0');
      -- Bit 63 defers status sampling until IRQ. Check the last result first.
      steps(words + 22) := read_reg(x"800000000000000C", x"0000000000000005", '0');
      steps(words + 23) := read_reg(x"0000000000000024", x"0000000000000201", '0');
      steps(words + 24) := read_reg(x"0000000000000028", x"0000000000000000", '0');
      steps(words + 25) := read_reg(x"000000000000002A", x"0000000000000000", '0');
      steps(words + 26) := read_reg(x"000000000000002C", x"0000000000000000", '0');
      steps(words + 27) := read_reg(x"000000000000002E", x"000000000000BFE0", '0');
      -- An out-of-range index must leave the previous selection unchanged.
      steps(words + 28) := write_reg(x"0000000000000024", x"0000000000000002", '0');
      steps(words + 29) := read_reg(x"0000000000000024", x"0000000000000201", '0');
      steps(words + 30) := write_reg(x"0000000000000024", x"0000000000000000", '0');
      steps(words + 31) := read_reg(x"0000000000000024", x"0000000000000200", '0');
      steps(words + 32) := read_reg(x"0000000000000028", x"0000000000000000", '0');
      steps(words + 33) := read_reg(x"000000000000002A", x"0000000000000000", '0');
      steps(words + 34) := read_reg(x"000000000000002C", x"0000000000000000", '0');
      steps(words + 35) := read_reg(x"000000000000002E", x"0000000000003FE0", '0');
      steps(words + 36) := write_reg(x"0000000000000008", x"0000000000000008", '0');
      steps(words + 37) := read_reg(x"000000000000000C", x"0000000000000000", '0');
    end if;
    return steps(0 to words + count - 1);
  end function;

  procedure retire(signal clk, ready : in std_logic) is
  begin
    for cycle in 1 to 4 loop
      wait until falling_edge(clk);
      assert ready = '0' report "Unexpected or extended READY" severity failure;
    end loop;
  end procedure;

  procedure check_sample(index : natural; expected, actual : sample_t; tolerance : natural) is
    variable delta : unsigned(63 downto 0);
  begin
    assert not is_x(actual.result) report "Unknown data at vector " & integer'image(index) severity failure;
    if unsigned(actual.result) >= unsigned(expected.result) then
      delta := unsigned(actual.result) - unsigned(expected.result);
    else
      delta := unsigned(expected.result) - unsigned(actual.result);
    end if;
    assert actual.flag = expected.flag and delta <= tolerance
      report "Vector " & integer'image(index) & " got " & to_hstring(actual.result) & "/" &
             std_logic'image(actual.flag) & ", expected " & to_hstring(expected.result) & "/" &
             std_logic'image(expected.flag) severity failure;
  end procedure;

  procedure transact(signal clk : in std_logic; signal start : out std_logic;
                     signal ready : in std_logic; signal request : out request_t;
                     constant stimulus : request_t) is
  begin
    assert ready = '0' report "Unexpected READY before START" severity failure;
    request <= stimulus;
    start <= '1';
    wait until falling_edge(clk);
    start <= '0';
    for cycle in 0 to 1024 loop
      assert not is_x(ready) report "Unknown READY" severity failure;
      if ready = '1' then
        return;
      end if;
      exit when cycle = 1024;
      wait until falling_edge(clk);
    end loop;
    assert false report "Timeout for " & to_hstring(stimulus.a) & "/" & to_hstring(stimulus.b) severity failure;
  end procedure;
end package body;

library ieee;
use ieee.std_logic_1164.all;

-- Wait for the interrupt before starting a marked transfer. The driver bounds the wait.
entity dnc_accelerator_launch is
  port (
    clk, rst_n, start, wait_irq, irq : in std_logic;
    launch : out std_logic
  );
end entity;

architecture sim of dnc_accelerator_launch is
  signal pending : std_logic;
begin
  launch <= (start and not wait_irq) or ((pending or start) and irq);

  process(clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' or launch = '1' then
        pending <= '0';
      elsif start = '1' and wait_irq = '1' then
        pending <= '1';
      end if;
    end if;
  end process;
end architecture;
