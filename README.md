# 8086 Clinic & Pharmacy Patient Queue & Billing System

A console-based **Clinic / Pharmacy Patient Queue & Billing System** written in **Intel 8086 Assembly Language** for the **emu8086** Microprocessor Emulator.

## Project Overview

This program manages patient intake queues, consultation/service selections, pharmacy medicine inventory dispensing, Senior Citizen / PWD discount calculations, and itemized patient billing entirely in memory using 16-bit x86 instructions, BIOS/DOS interrupts (`INT 21h`), and modular subroutines.

## Team Members

1. Izeah D. Arquillano
2. Roxane K-Anne D. Esquejo
3. Ma. Victoria C. Narte

## Core Features

1. **Register Patient to Queue**
   - Captures Patient Queue ID (`1001–9999`), Patient Name (up to 19 characters), Patient Age (`1–120`), and Service Type (`1` Consultation, `2` Dental Care, `3` Lab Diagnostics, `4` Pharmacy Only).
   - Automatically flags Senior Citizen discount eligibility when `Age >= 60` (or manual PWD flag).
   - Validates duplicate Patient IDs, out-of-range inputs, and string buffer limits across up to 10 parallel patient records.
2. **View Current Patient Queue**
   - Displays all registered patients in order with Queue ID, Name, Age, Service, and Status (`WAITING` / `SERVED`).
3. **Dispense Medicine & Process Patient Billing (Checkout)**
   - Searches for a `WAITING` patient by ID and looks up the base service fee (`500`, `800`, `1200`, `0`).
   - Optionally dispenses pharmacy medicine (`1–4`, or `0` for none), validates stock, deducts dispensed quantity, and computes `Medicine Subtotal = Quantity * MED_PRICE[DI]`.
   - Computes Gross Total, applies a **25% Senior/PWD discount** via bit-shifting (`SHR AX, 2`), calculates Net Amount Payable, marks the patient `SERVED`, and updates `DAILY_REVENUE`.
4. **Restock & View Pharmacy Inventory**
   - Displays all predefined medicines with Code, Name, Unit Price, Remaining Stock, and `[LOW STOCK]` flag when `MED_STOCK <= 5`, with an option to add incoming stock.
5. **View Daily Clinic & Pharmacy Summary Report**
   - Displays total patients registered, served vs. waiting counts, remaining stock info, and Total Daily Clinic Revenue.
6. **Exit Program**
   - Cleanly returns control to DOS via `INT 21h` (`AH = 4Ch`).

## Repository Structure

```text
clinic-pharmacy-8086/
├── src/
│   └── clinic_system.asm        # Main emu8086 assembly source code
├── docs/
│   ├── screenshots/             # emu8086 console output test screenshots
│   └── technical_doc.pdf        # System flowchart + test cases documentation
├── .gitignore                   # Ignores compiled emu8086 artifacts
└── README.md
```

## How to Run

1. Open **emu8086**.
2. Click **Open** and select `src/clinic_system.asm`.
3. Click **Emulate**, then click **Run** to interact with the console menu.

## Team Members

1. Izeah D. Arquillano
2. Roxane K-Anne D. Esquejo
3. Ma. Victoria C. Narte
