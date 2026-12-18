; Clinic / Pharmacy Patient Queue & Billing System (emu8086)

.MODEL SMALL
.STACK 100h

.DATA
    MAX_PATIENTS    EQU 10
    NAME_SIZE       EQU 20
    LOW_STOCK_LIM   EQU 5

    PAT_IDS         DW 10 DUP(0)            ; 4-digit ID (1001-9999; 0 = empty)
    PAT_NAMES       DB 200 DUP('$')         ; 10 x 20-byte slots
    PAT_AGE         DB 10 DUP(0)            ; 1-120 (Age >= 60 -> senior discount)
    PAT_SERVICE     DB 10 DUP(0)            ; 1=Consult, 2=Dental, 3=Lab, 4=Pharmacy
    PAT_DISC        DB 10 DUP(0)            ; 1 = Senior/PWD discount, 0 = none
    PAT_STATUS      DB 10 DUP(0)            ; 0 = WAITING, 1 = SERVED
    PAT_COUNT       DB 0

    ; 1=Consultation (500), 2=Dental Care (800), 3=Lab Diagnostics (1200), 4=Pharmacy Only (0)
    SERVICE_FEES    DW 500, 800, 1200, 0

    MED_PRICES      DW 50, 120, 80, 150     ; Unit prices for medicines 1 to 4
    MED_STOCK       DB 30, 20, 25, 15       ; Remaining stock counts (0-255)
    MED_NAME_1      DB 'Paracetamol 500mg$'
    MED_NAME_2      DB 'Amoxicillin 500mg$'
    MED_NAME_3      DB 'Cetirizine 10mg  $'
    MED_NAME_4      DB 'Vitamin C 500mg  $'
    DAILY_REVENUE   DW 0

    ; INT 21h / 0Ah buffers: [0]=max incl. CR, [1]=actual len, [2..]=chars
    NUM_BUF         DB 6, 0, 6 DUP(0)
    NAME_BUF        DB 20, 0, 20 DUP('$')

    ; Temporary storage while validating inputs before saving to parallel arrays
    TEMP_ID         DW 0
    TEMP_AGE        DB 0
    TEMP_SVC        DB 0
    TEMP_DISC       DB 0

    ; Strings for console output
    NL              DB 0Dh, 0Ah, '$'
    HEADER_LINE     DB '==========================================', 0Dh, 0Ah, '$'
    TITLE_MSG       DB '    8086 CLINIC & PHARMACY QUEUE SYSTEM   ', 0Dh, 0Ah, '$'
    MENU_MSG        DB '[1] Register Patient to Queue', 0Dh, 0Ah
                    DB '[2] View Current Patient Queue', 0Dh, 0Ah
                    DB '[3] Dispense Medicine & Bill Patient', 0Dh, 0Ah
                    DB '[4] View / Restock Pharmacy Inventory', 0Dh, 0Ah
                    DB '[5] View Daily Clinic & Sales Summary', 0Dh, 0Ah
                    DB '[6] Exit Program', 0Dh, 0Ah
                    DB '------------------------------------------', 0Dh, 0Ah
                    DB 'Enter Choice: $'

    INVALID_CHOICE  DB 0Dh, 0Ah, '[ERROR] Invalid choice. Please enter 1 to 6.', 0Dh, 0Ah, '$'
    STUB_MSG        DB 0Dh, 0Ah, '[INFO] This module is not implemented yet.', 0Dh, 0Ah, '$'
    MSG_PAUSE       DB 0Dh, 0Ah, 'Press any key to return to main menu...$'
    EXIT_MSG        DB 0Dh, 0Ah, 'Thank you for using the Clinic & Pharmacy System. Goodbye!', 0Dh, 0Ah, '$'

    MSG_FULL        DB 0Dh, 0Ah, '[ERROR] Queue is full (Max 10 patients reached).', 0Dh, 0Ah, '$'
    MSG_CANCEL      DB '[INFO] Registration cancelled.', 0Dh, 0Ah, '$'

    PROMPT_ID       DB 0Dh, 0Ah, 'Enter Patient Queue ID (1001-9999): $'
    ERR_ID          DB '[ERROR] Invalid ID. Enter 1001 to 9999 (or 0 to cancel).', 0Dh, 0Ah, '$'
    ERR_DUP_ID      DB '[ERROR] Duplicate Patient ID. Please enter a unique ID.', 0Dh, 0Ah, '$'

    PROMPT_NAME     DB 'Enter Patient Name (Max 19 chars): $'
    ERR_NAME        DB '[ERROR] Name cannot be blank. Please type the patient name.', 0Dh, 0Ah, '$'

    PROMPT_AGE      DB 'Enter Patient Age (1-120): $'
    ERR_AGE         DB '[ERROR] Invalid age. Please enter a number from 1 to 120.', 0Dh, 0Ah, '$'
    PROMPT_PWD      DB 'PWD Discount? [1-Yes, 0-No]: $'
    ERR_PWD         DB '[ERROR] Please enter 1 for Yes or 0 for No.', 0Dh, 0Ah, '$'

    SVC_MENU        DB 'Select Service [1-Consult, 2-Dental, 3-Lab, 4-Pharmacy]: $'
    ERR_SVC         DB '[ERROR] Invalid service code. Please enter 1 to 4.', 0Dh, 0Ah, '$'

    MSG_OK_1        DB '[OK] Patient $'
    MSG_OK_SR       DB ' queued (Senior Citizen Discount Flag: ACTIVE).', 0Dh, 0Ah, '$'
    MSG_OK_PWD      DB ' queued (PWD Discount Flag: ACTIVE).', 0Dh, 0Ah, '$'
    MSG_OK_REG      DB ' queued (Senior Citizen Discount Flag: NONE).', 0Dh, 0Ah, '$'

.CODE
MAIN PROC
    ; Point DS to the .DATA segment (8086 requires loading via AX first)
    MOV AX, @DATA
    MOV DS, AX

MENU_LOOP:
    ; Print the menu header and options using DX as the string pointer
    CALL PRINT_NL
    LEA DX, HEADER_LINE
    CALL PRINT_STR
    LEA DX, TITLE_MSG
    CALL PRINT_STR
    LEA DX, HEADER_LINE
    CALL PRINT_STR
    LEA DX, MENU_MSG
    CALL PRINT_STR

    MOV AH, 01h             ; read menu choice into AL
    INT 21h
    PUSH AX
    CALL PRINT_NL
    POP AX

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

    LEA DX, INVALID_CHOICE
    CALL PRINT_STR
    CALL PAUSE_KEY
    JMP MENU_LOOP

DO_REGISTER:
    CALL REGISTER_PATIENT
    CALL PAUSE_KEY
    JMP MENU_LOOP

DO_VIEW_QUEUE:
    CALL VIEW_QUEUE
    CALL PAUSE_KEY
    JMP MENU_LOOP

DO_BILLING:
    CALL PROCESS_BILLING
    CALL PAUSE_KEY
    JMP MENU_LOOP

DO_INVENTORY:
    CALL MANAGE_INVENTORY
    CALL PAUSE_KEY
    JMP MENU_LOOP

DO_SUMMARY:
    CALL VIEW_SUMMARY
    CALL PAUSE_KEY
    JMP MENU_LOOP

DO_EXIT:
    LEA DX, EXIT_MSG
    CALL PRINT_STR
    MOV AH, 4Ch
    INT 21h
MAIN ENDP

; Option 1: Register Patient to Queue
; Validates capacity if less than 10, unique 4-digit ID (1001-9999, or 0 to cancel), buffered name
; (1-19 chars), age (1-120, auto-flags Senior if >= 60 or asks PWD flag if < 60), and
; service code (1-4), then writes all fields into parallel arrays at index PAT_COUNT.
REGISTER_PATIENT PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    ; Reject registration if all 10 patient slots are already used
    MOV AL, PAT_COUNT
    CMP AL, MAX_PATIENTS
    JB REG_ID_PROMPT        ; Jump if PAT_COUNT < 10 (slot available)
    LEA DX, MSG_FULL
    CALL PRINT_STR
    JMP REG_DONE

    ; Input Patient ID (1001-9999, 0 cancels, no duplicates)
REG_ID_PROMPT:
    LEA DX, PROMPT_ID
    CALL PRINT_STR
    CALL READ_NUM           ; Returns AX = parsed value, CF = 1 on invalid/overflow
    JC REG_ID_ERR           ; Jump if non-digit, empty, or > 65535

    CMP AX, 0               ; Allow user to cancel with 0
    JE REG_CANCEL

    CMP AX, 1001
    JB REG_ID_ERR           ; Jump if ID < 1001
    CMP AX, 9999
    JA REG_ID_ERR           ; Jump if ID > 9999

    CALL SEARCH_ID          ; Checks PAT_IDS[0..PAT_COUNT-1]; CF = 0 means duplicate
    JNC REG_ID_DUP          ; Jump if ID was already found
    MOV TEMP_ID, AX
    JMP REG_NAME_PROMPT

REG_CANCEL:
    LEA DX, MSG_CANCEL
    CALL PRINT_STR
    JMP REG_DONE

REG_ID_ERR:
    LEA DX, ERR_ID
    CALL PRINT_STR
    JMP REG_ID_PROMPT

REG_ID_DUP:
    LEA DX, ERR_DUP_ID
    CALL PRINT_STR
    JMP REG_ID_PROMPT

    ; Input Patient Name (buffered at 19 chars + CR to prevent overflow)
REG_NAME_PROMPT:
    LEA DX, PROMPT_NAME
    CALL PRINT_STR

    MOV BYTE PTR NAME_BUF, NAME_SIZE
    MOV BYTE PTR NAME_BUF+1, 0
    LEA DX, NAME_BUF
    MOV AH, 0Ah
    INT 21h
    CALL PRINT_NL

    MOV CL, NAME_BUF+1
    CMP CL, 0
    JNE REG_AGE_PROMPT
    LEA DX, ERR_NAME
    CALL PRINT_STR
    JMP REG_NAME_PROMPT

    ; Input Patient Age (1-120); Age >= 60 auto-sets Senior discount
REG_AGE_PROMPT:
    LEA DX, PROMPT_AGE
    CALL PRINT_STR
    CALL READ_NUM
    JC REG_AGE_ERR
    CMP AX, 1
    JB REG_AGE_ERR
    CMP AX, 120
    JA REG_AGE_ERR

    MOV TEMP_AGE, AL
    CMP AL, 60              ; Senior Citizen eligibility check
    JB REG_PWD_PROMPT       ; Jump if Age < 60 to check optional PWD flag

    MOV TEMP_DISC, 1
    JMP REG_SVC_PROMPT

REG_AGE_ERR:
    LEA DX, ERR_AGE
    CALL PRINT_STR
    JMP REG_AGE_PROMPT

    ; Manual PWD flag for patients under 60
REG_PWD_PROMPT:
    LEA DX, PROMPT_PWD
    CALL PRINT_STR
    CALL READ_NUM
    JC REG_PWD_ERR
    CMP AX, 1
    JA REG_PWD_ERR
    MOV TEMP_DISC, AL
    JMP REG_SVC_PROMPT

REG_PWD_ERR:
    LEA DX, ERR_PWD
    CALL PRINT_STR
    JMP REG_PWD_PROMPT

    ; Read and validate Service Type (1=Consult, 2=Dental, 3=Lab, 4=Pharmacy Only)
REG_SVC_PROMPT:
    LEA DX, SVC_MENU
    CALL PRINT_STR
    CALL READ_NUM
    JC REG_SVC_ERR
    CMP AX, 1
    JB REG_SVC_ERR
    CMP AX, 4
    JA REG_SVC_ERR

    MOV TEMP_SVC, AL
    JMP REG_SAVE

REG_SVC_ERR:
    LEA DX, ERR_SVC
    CALL PRINT_STR
    JMP REG_SVC_PROMPT

REG_SAVE:
    XOR BX, BX
    MOV BL, PAT_COUNT

    MOV SI, BX
    SHL SI, 1
    MOV AX, TEMP_ID
    MOV PAT_IDS[SI], AX

    MOV AX, BX
    MOV CL, NAME_SIZE
    MUL CL
    MOV DI, AX

    MOV CX, NAME_SIZE
    PUSH DI
REG_CLR_NAME:
    MOV PAT_NAMES[DI], '$'
    INC DI
    LOOP REG_CLR_NAME
    POP DI

    XOR CX, CX
    MOV CL, NAME_BUF+1
    LEA SI, NAME_BUF+2
REG_CPY_NAME:
    MOV AL, [SI]
    MOV PAT_NAMES[DI], AL
    INC SI
    INC DI
    LOOP REG_CPY_NAME
    MOV PAT_NAMES[DI], '$'

    MOV AL, TEMP_AGE
    MOV PAT_AGE[BX], AL
    MOV AL, TEMP_SVC
    MOV PAT_SERVICE[BX], AL
    MOV AL, TEMP_DISC
    MOV PAT_DISC[BX], AL
    MOV PAT_STATUS[BX], 0   ; WAITING

    INC PAT_COUNT

    ; Print registration confirmation with Patient ID and discount status
    LEA DX, MSG_OK_1
    CALL PRINT_STR
    MOV AX, TEMP_ID
    CALL PRINT_NUM

    CMP TEMP_DISC, 1
    JNE REG_SHOW_NONE
    CMP TEMP_AGE, 60
    JB REG_SHOW_PWD
    LEA DX, MSG_OK_SR
    CALL PRINT_STR
    JMP REG_DONE

REG_SHOW_PWD:
    LEA DX, MSG_OK_PWD
    CALL PRINT_STR
    JMP REG_DONE

REG_SHOW_NONE:
    LEA DX, MSG_OK_REG
    CALL PRINT_STR

REG_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
REGISTER_PATIENT ENDP

; Option 2: View Current Patient Queue (Person 2)
VIEW_QUEUE PROC
    LEA DX, STUB_MSG
    CALL PRINT_STR
    RET
VIEW_QUEUE ENDP

; Option 3: Dispense Medicine & Bill Patient (Person 2)
PROCESS_BILLING PROC
    LEA DX, STUB_MSG
    CALL PRINT_STR
    RET
PROCESS_BILLING ENDP

; Option 4: View & Restock Pharmacy Inventory (Person 3)
MANAGE_INVENTORY PROC
    LEA DX, STUB_MSG
    CALL PRINT_STR
    RET
MANAGE_INVENTORY ENDP

; Option 5: Daily Clinic & Pharmacy Summary (Person 3)
VIEW_SUMMARY PROC
    LEA DX, STUB_MSG
    CALL PRINT_STR
    RET
VIEW_SUMMARY ENDP

; Wait for any key without echo
PAUSE_KEY PROC
    PUSH AX
    PUSH DX
    LEA DX, MSG_PAUSE
    CALL PRINT_STR
    MOV AH, 07h
    INT 21h
    POP DX
    POP AX
    RET
PAUSE_KEY ENDP

; Print '$'-terminated string at DX
PRINT_STR PROC
    PUSH AX
    MOV AH, 09h
    INT 21h
    POP AX
    RET
PRINT_STR ENDP

PRINT_NL PROC
    PUSH DX
    LEA DX, NL
    CALL PRINT_STR
    POP DX
    RET
PRINT_NL ENDP

; Print unsigned 16-bit integer in AX
PRINT_NUM PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    MOV BX, 10
    XOR CX, CX

    CMP AX, 0
    JNE PN_DIV_LOOP
    MOV DL, '0'
    MOV AH, 02h
    INT 21h
    JMP PN_DONE

PN_DIV_LOOP:
    XOR DX, DX
    DIV BX                  ; AX = quotient, DX = remainder
    PUSH DX
    INC CX
    CMP AX, 0
    JNE PN_DIV_LOOP

PN_PRINT_LOOP:
    POP DX
    ADD DL, '0'
    MOV AH, 02h
    INT 21h
    LOOP PN_PRINT_LOOP

PN_DONE:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_NUM ENDP

READ_NUM PROC
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV BYTE PTR NUM_BUF, 6
    MOV BYTE PTR NUM_BUF+1, 0
    LEA DX, NUM_BUF
    MOV AH, 0Ah
    INT 21h
    CALL PRINT_NL

    XOR CX, CX
    MOV CL, NUM_BUF+1
    CMP CL, 0
    JE RN_FAIL              ; Reject empty input

    LEA SI, NUM_BUF+2
    XOR AX, AX
    MOV BX, 10

RN_PARSE_LOOP:
    MOV DL, [SI]
    CMP DL, '0'
    JB RN_FAIL              ; Reject ASCII below '0'
    CMP DL, '9'
    JA RN_FAIL              ; Reject ASCII above '9'
    SUB DL, '0'             ; Convert ASCII digit to numeric 0..9

    PUSH DX                 ; Save current digit across MUL
    MUL BX                  ; DX:AX = AX * 10
    CMP DX, 0               ; check 16-bit overflow
    POP DX
    JNE RN_FAIL

    XOR DH, DH
    ADD AX, DX
    JC RN_FAIL              ; check 16-bit overflow

    INC SI
    LOOP RN_PARSE_LOOP

    CLC
    JMP RN_DONE

RN_FAIL:
    XOR AX, AX
    STC

RN_DONE:
    POP SI
    POP DX
    POP CX
    POP BX
    RET
READ_NUM ENDP

; Search PAT_IDS for AX; returns BX = index & CF = 0 if found, CF = 1 if not
SEARCH_ID PROC
    PUSH CX
    PUSH SI

    XOR CX, CX
    MOV CL, PAT_COUNT
    CMP CL, 0
    JE SID_NOT_FOUND        ; Nothing to search if queue is empty

    XOR BX, BX
    XOR SI, SI

SID_LOOP:
    CMP PAT_IDS[SI], AX
    JE SID_FOUND
    INC BX
    ADD SI, 2               ; Advance to next 16-bit word in PAT_IDS
    LOOP SID_LOOP

SID_NOT_FOUND:
    STC
    JMP SID_DONE

SID_FOUND:
    CLC

SID_DONE:
    POP SI
    POP CX
    RET
SEARCH_ID ENDP

END MAIN
