-- SPDX-FileCopyrightText: Donovan Worrell
-- SPDX-License-Identifier: Apache-2.0
--
-- MAME autoboot script: ATX-SPEC-022 conformance check 2 (unmapped access),
-- with the fabric control, board identity and address-map behaviour that
-- milestone M0 implements in src/mame/atarix/atarix.cpp.
--
-- Every access goes through the CPU program space with side effects
-- enabled, so it reaches the same handlers as a CPU access would. The script
-- runs once, after -autoboot_delay, while the ROM monitor sits at its prompt
-- (the monitor touches no fabric register). It writes one line per check to
-- ATARIX_CONFORMANCE_LOG (default: conformance.log), then a RESULT line, and
-- stops the machine. check_fabric.py judges the log.

local space = manager.machine.devices[":maincpu"].spaces["program"]

local FABRIC = 0x00d000          -- fabric control block
local FAB_VERSION = FABRIC + 0
local FAB_STATUS = FABRIC + 1
local FAB_CONTROL = FABRIC + 2
local FAB_FAULT = FABRIC + 3     -- fault status, write 1 to clear
local FAB_FADDR = FABRIC + 4     -- fault address, 24-bit little-endian, +4..+6
local BOARD = 0x00c300           -- board identity block
local UART_STATUS = 0x00c001

local FAULT_UNASSIGNED = 0x01

local lines = {}
local failures = 0

local function hex(value, digits)
    return string.format("$%0" .. digits .. "X", value)
end

local function rd(address) return space:read_u8(address) end
local function wr(address, data) space:write_u8(address, data) end

local function fault_status() return rd(FAB_FAULT) end
local function fault_address()
    return rd(FAB_FADDR) | (rd(FAB_FADDR + 1) << 8) | (rd(FAB_FADDR + 2) << 16)
end
local function clear_faults() wr(FAB_FAULT, 0xff) end

-- Runs one named check. body() returns nil on success or a failure message.
local function check(name, body)
    local ok, err = pcall(body)
    if ok and err == nil then
        lines[#lines + 1] = "PASS " .. name
    else
        failures = failures + 1
        lines[#lines + 1] = "FAIL " .. name .. ": " .. tostring(err)
    end
end

local function expect(what, actual, expected, digits)
    if actual ~= expected then
        error(string.format("%s is %s, expected %s", what, hex(actual, digits), hex(expected, digits)), 0)
    end
end

-- The fault registers must be clean, then must show bit 0 and the address.
local function expect_fault_at(address)
    expect("fault status", fault_status(), FAULT_UNASSIGNED, 2)
    expect("fault address", fault_address(), address, 6)
end

local function expect_no_fault(context)
    local status = fault_status()
    if status ~= 0 then
        error(string.format("%s set fault status %s (address %s)", context,
            hex(status, 2), hex(fault_address(), 6)), 0)
    end
end

local function run_checks()
    -- Fabric control identity registers.
    check("fabric.version", function()
        expect("fabric version ($00D000)", rd(FAB_VERSION), 0x01, 2)
    end)
    check("fabric.status_ready", function()
        expect("fabric status ($00D001)", rd(FAB_STATUS), 0x01, 2)
    end)

    -- The monitor makes no unassigned access during boot.
    check("fault.clean_after_boot", function()
        expect_no_fault("boot")
    end)

    -- Unassigned read in the I/O aperture: $FF, bit 0, address latched.
    check("unassigned.read_C100", function()
        clear_faults()
        expect_no_fault("clearing faults")
        expect("read of $00C100", rd(0x00c100), 0xff, 2)
        expect_fault_at(0x00c100)
    end)

    -- Fault status is write-1-to-clear. The fault above is still pending.
    check("fault.w1c_zero_keeps_bit", function()
        wr(FAB_FAULT, 0x00)
        expect("fault status after writing $00", fault_status(), FAULT_UNASSIGNED, 2)
    end)
    check("fault.w1c_other_bits_keep_bit", function()
        wr(FAB_FAULT, 0xfe)
        expect("fault status after writing $FE", fault_status(), FAULT_UNASSIGNED, 2)
    end)
    check("fault.w1c_bit0_clears", function()
        wr(FAB_FAULT, 0x01)
        expect("fault status after writing $01", fault_status(), 0x00, 2)
    end)

    -- Unassigned write in the fabric window: ignored, bit 0, address latched.
    check("unassigned.write_F00000", function()
        clear_faults()
        wr(0xf00000, 0x5a)
        expect_fault_at(0xf00000)
        clear_faults()
        expect("read-back of $F00000", rd(0xf00000), 0xff, 2)
        expect_fault_at(0xf00000)
    end)

    -- Ends of the unmapped ranges, read and write.
    for _, address in ipairs({ 0x00dfff, 0xfeffff }) do
        check("unassigned.read_" .. string.format("%06X", address), function()
            clear_faults()
            expect("read of " .. hex(address, 6), rd(address), 0xff, 2)
            expect_fault_at(address)
        end)
        check("unassigned.write_" .. string.format("%06X", address), function()
            clear_faults()
            wr(address, 0x00)
            expect_fault_at(address)
        end)
    end

    -- Writes to the boot ROM, in its bank-0 mirror and in bank $FF: the ROM
    -- is unchanged, bit 0 is set and the written address is latched.
    for _, address in ipairs({ 0x00e000, 0x00fffe, 0xff0000, 0xffffff }) do
        check("rom.write_" .. string.format("%06X", address), function()
            clear_faults()
            local before = rd(address)
            expect_no_fault("ROM read at " .. hex(address, 6))
            wr(address, before ~ 0xff)
            expect_fault_at(address)
            expect("ROM byte at " .. hex(address, 6) .. " after write", rd(address), before, 2)
        end)
    end

    -- The bank-0 window shows the top 8 KiB of the boot ROM.
    check("rom.mirror_matches_bank_ff", function()
        clear_faults()
        for _, offset in ipairs({ 0x0000, 0x0001, 0x1000, 0x1ffa, 0x1ffc, 0x1ffe, 0x1fff }) do
            expect("byte at " .. hex(0x00e000 + offset, 6), rd(0x00e000 + offset), rd(0xffe000 + offset), 2)
        end
        expect_no_fault("ROM reads")
    end)

    -- Fabric control keeps bits 0, 1 and 3 only; bit 2 (DMA) reads 0.
    check("fabric.control_mask", function()
        clear_faults()
        local saved = rd(FAB_CONTROL)
        local cases = { { 0xff, 0x0b }, { 0x04, 0x00 }, { 0x0b, 0x0b }, { 0xf4, 0x00 }, { 0x01, 0x01 }, { 0x00, 0x00 } }
        for _, case in ipairs(cases) do
            wr(FAB_CONTROL, case[1])
            expect("control after writing " .. hex(case[1], 2), rd(FAB_CONTROL), case[2], 2)
        end
        wr(FAB_CONTROL, saved)
        expect_no_fault("fabric control accesses")
    end)

    -- Board identity: vendor $0000, board $0816, revision $EA, flags 0.
    check("board.identity", function()
        clear_faults()
        local expected = { 0x00, 0x00, 0x16, 0x08, 0xea, 0x00 }
        for offset, value in ipairs(expected) do
            expect("board identity +" .. (offset - 1), rd(BOARD + offset - 1), value, 2)
        end
        expect("board ID (16-bit)", rd(BOARD + 2) | (rd(BOARD + 3) << 8), 0x0816, 4)
        expect_no_fault("board identity reads")
    end)
    check("board.identity_read_only", function()
        clear_faults()
        wr(BOARD + 4, 0x00)
        wr(BOARD + 2, 0x00)
        expect("revision after write", rd(BOARD + 4), 0xea, 2)
        expect("board ID low after write", rd(BOARD + 2), 0x16, 2)
        expect_no_fault("board identity writes")
    end)

    -- Address-map precedence: blocks mapped after the unassigned
    -- $00C000-$00DFFF and $F00000-$FEFFFF handlers must win over them.
    check("precedence.io_blocks", function()
        clear_faults()
        local status = rd(UART_STATUS)
        if (status & 0x02) == 0 then
            error("UART status " .. hex(status, 2) .. " lacks TX ready (bit 1)", 0)
        end
        rd(0x00c0ff)            -- last UART-block byte (reserved, reads $00)
        rd(BOARD + 0xff)        -- last board-identity byte
        rd(FABRIC + 0xff)       -- last fabric-control byte
        expect_no_fault("UART, board identity and fabric reads")
    end)
    check("precedence.ram", function()
        clear_faults()
        for _, address in ipairs({ 0x000000, 0x00bfff, 0x010000, 0x7fffff, 0xefffff }) do
            local saved = rd(address)
            wr(address, 0xa5)
            expect("RAM at " .. hex(address, 6), rd(address), 0xa5, 2)
            wr(address, 0x5a)
            expect("RAM at " .. hex(address, 6), rd(address), 0x5a, 2)
            wr(address, saved)
        end
        expect_no_fault("RAM accesses")
    end)

    clear_faults()
end

local function write_log()
    local total = #lines
    lines[#lines + 1] = string.format("RESULT %s %d/%d", failures == 0 and "PASS" or "FAIL",
        total - failures, total)
    local path = os.getenv("ATARIX_CONFORMANCE_LOG") or "conformance.log"
    local file = assert(io.open(path, "wb"))
    file:write(table.concat(lines, "\n"), "\n")
    file:close()
end

local ok, err = pcall(run_checks)
if not ok then
    failures = failures + 1
    lines[#lines + 1] = "FAIL script: " .. tostring(err)
end
write_log()
manager.machine:exit()
