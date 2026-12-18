; Clinic / Pharmacy Patient Queue & Billing System (emu8086)

.MODEL SMALL
.STACK 100h

.DATA
    MAX_PATIENTS    EQU 10
    NAME_SIZE       EQU 20
    LOW_STOCK_LIM   EQU 5

    ; Parallel patient arrays (up to 10 records)
    PAT_IDS         DW 10 DUP(0)            ; 4-digit Patient IDs (0 = empty)
    PAT_NAMES       DB 200 DUP('$')         ; 10 records x 20 bytes (Index * 20)
    PAT_AGE         DB 10 DUP(0)            ; Patient age (1-120)
    PAT_SERVICE     DB 10 DUP(0)            ; Service code (1-4)
    PAT_DISC        DB 10 DUP(0)            ; Discount flag (1 = Senior/PWD, 0 = None)
    PAT_STATUS      DB 10 DUP(0)            ; 0 = WAITING, 1 = SERVED
    PAT_COUNT       DB 0                    ; Number of registered patients

    ; Services: 1=Consultation (500), 2=Dental (800), 3=Lab (1200), 4=Pharmacy Only (0)
    SERVICE_FEES    DW 500, 800, 1200, 0

    ; Medicines: 1=Paracetamol, 2=Amoxicillin, 3=Cetirizine, 4=Vitamin C
    MED_PRICES      DW 50, 120, 80, 150
    MED_STOCK       DB 30, 20, 25, 15
    MED_NAME_1      DB 'Paracetamol 500mg$'
    MED_NAME_2      DB 'Amoxicillin 500mg$'
    MED_NAME_3      DB 'Cetirizine 10mg  $'
    MED_NAME_4      DB 'Vitamin C 500mg  $'

    DAILY_REVENUE   DW 0                    ; Accumulator for total net collections

    NL              DB 0Dh, 0Ah, '$'
    HEADER_LINE     DB 0Dh, 0Ah, '==========================================', 0Dh, 0Ah, '$'
    TITLE_MSG       DB '    8086 CLINIC & PHARMACY QUEUE SYSTEM   ', 0Dh, 0Ah, '$'
    MENU_MSG        DB '[1] Register Patient to Queue', 0Dh, 0Ah
                    DB '[2] View Current Patient Queue', 0Dh, 0Ah
                    DB '[3] Dispense Medicine & Bill Patient', 0Dh, 0Ah
                    DB '[4] View / Restock Pharmacy Inventory', 0Dh, 0Ah
                    DB '[5] View Daily Clinic & Sales Summary', 0Dh, 0Ah
                    DB '[6] Exit Program', 0Dh, 0Ah
                    DB '------------------------------------------', 0Dh, 0Ah
                    DB 'Enter Choice: $'

    INVALID_CHOICE  DB 0Dh, 0Ah, '[ERROR] Invalid choice. Please enter 1-6.', 0Dh, 0Ah, '$'
    STUB_MSG        DB 0Dh, 0Ah, '[TODO] Subroutine not yet implemented.', 0Dh, 0Ah, '$'
    EXIT_MSG        DB 0Dh, 0Ah, 'Exiting Clinic & Pharmacy System. Goodbye!', 0Dh, 0Ah, '$'

.CODE
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX

MENU_LOOP:
    ; Display main menu banner and options
    LEA DX, HEADER_LINE
    CALL PRINT_STR
    LEA DX, TITLE_MSG
    CALL PRINT_STR
    LEA DX, HEADER_LINE
    CALL PRINT_STR
    LEA DX, MENU_MSG
    CALL PRINT_STR

    ; Read single-character menu choice (INT 21h, AH = 01h)
    MOV AH, 01h
    INT 21h

    CMP AL, '1'
    JE DO_REGISTER
    CMP AL, '2'
    JE DO_VIEW_QUEUE
    CMP AL, '3'
    JE DO_BILLING
    CMP AL, '4'
    JE DO_INVENTORY
    CMP AL, '5'
    JE DO_SUMMARY
    CMP AL, '6'
    JE DO_EXIT

    ; Invalid choice fallback
    LEA DX, INVALID_CHOICE
    CALL PRINT_STR
    JMP MENU_LOOP

DO_REGISTER:
    CALL REGISTER_PATIENT
    JMP MENU_LOOP

DO_VIEW_QUEUE:
    CALL VIEW_QUEUE
    JMP MENU_LOOP

DO_BILLING:
    CALL PROCESS_BILLING
    JMP MENU_LOOP

DO_INVENTORY:
    CALL MANAGE_INVENTORY
    JMP MENU_LOOP

DO_SUMMARY:
    CALL VIEW_SUMMARY
    JMP MENU_LOOP

DO_EXIT:
    LEA DX, EXIT_MSG
    CALL PRINT_STR
    MOV AH, 4Ch             ; Terminate program and return to DOS
    INT 21h
MAIN ENDP

; Option 1: Register Patient to Queue
REGISTER_PATIENT PROC
    LEA DX, STUB_MSG
    CALL PRINT_STR
    RET
REGISTER_PATIENT ENDP

; Option 2: View Current Patient Queue
VIEW_QUEUE PROC
    LEA DX, STUB_MSG
    CALL PRINT_STR
    RET
VIEW_QUEUE ENDP

; Option 3: Dispense Medicine & Process Patient Billing
PROCESS_BILLING PROC
    LEA DX, STUB_MSG
    CALL PRINT_STR
    RET
PROCESS_BILLING ENDP

; Option 4: View & Restock Pharmacy Inventory
MANAGE_INVENTORY PROC
    LEA DX, STUB_MSG
    CALL PRINT_STR
    RET
MANAGE_INVENTORY ENDP

; Option 5: View Daily Clinic & Pharmacy Summary Report
VIEW_SUMMARY PROC
    LEA DX, STUB_MSG
    CALL PRINT_STR
    RET
VIEW_SUMMARY ENDP

; Prints '$'-terminated string pointed to by DX
PRINT_STR PROC
    PUSH AX
    MOV AH, 09h
    INT 21h
    POP AX
    RET
PRINT_STR ENDP

END MAIN
