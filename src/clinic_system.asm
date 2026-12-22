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
    MED_NAME_PTRS   DW OFFSET MED_NAME_1, OFFSET MED_NAME_2, OFFSET MED_NAME_3, OFFSET MED_NAME_4
    DAILY_REVENUE   DW 0

    ; INT 21h / 0Ah buffers: [0]=max incl. CR, [1]=actual len, [2..]=chars
    NUM_BUF         DB 6, 0, 6 DUP(0)
    NAME_BUF        DB 20, 0, 20 DUP('$')

    ; Temporary storage while validating inputs before saving to parallel arrays
    TEMP_ID         DW 0
    TEMP_AGE        DB 0
    TEMP_SVC        DB 0
    TEMP_DISC       DB 0

    ; Temporary storage for Option 3 (Billing & Checkout) calculations
    BILL_IDX        DB 0
    BILL_SVC_FEE    DW 0
    BILL_MED_CODE   DB 0
    BILL_MED_QTY    DW 0
    BILL_MED_PRICE  DW 0
    BILL_MED_SUB    DW 0
    BILL_GROSS      DW 0
    BILL_DISCOUNT   DW 0
    BILL_NET        DW 0

    ; Temporary storage for Option 4 (Inventory) and Option 5 (Summary)
    INV_IDX         DW 0
    SUM_SERVED      DW 0
    SUM_WAITING     DW 0
    SUM_UNITS       DW 0
    SUM_STOCK_VAL   DW 0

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
    MSG_PAUSE       DB 0Dh, 0Ah, 'Press any key to return to main menu...$'
    EXIT_MSG        DB 0Dh, 0Ah, 'Thank you for using the Clinic & Pharmacy System. Goodbye!', 0Dh, 0Ah, '$'

    MSG_FULL        DB 0Dh, 0Ah, '[ERROR] Queue is full (Max 10 patients reached).', 0Dh, 0Ah, '$'
    MSG_CANCEL      DB '[INFO] Registration cancelled.', 0Dh, 0Ah, '$'

    PROMPT_ID       DB 0Dh, 0Ah, 'Enter Patient Queue ID (1001-9999): $'
    ERR_ID          DB '[ERROR] Invalid ID. Enter 1001 to 9999 (or 0 to cancel).', 0Dh, 0Ah, '$'
    ERR_DUP_ID      DB '[ERROR] Duplicate Patient ID. Please enter a unique ID.', 0Dh, 0Ah, '$'

    PROMPT_NAME     DB 'Enter Patient Name (Max 19 chars): $'
    ERR_NAME        DB '[ERROR] Name cannot be blank. Please type the patient name.', 0Dh, 0Ah, '$'
    ERR_NAME_ALPHA  DB '[ERROR] Invalid name. Name must contain at least one letter.', 0Dh, 0Ah, '$'

    PROMPT_AGE      DB 'Enter Patient Age (1-120): $'
    ERR_AGE         DB '[ERROR] Invalid age. Please enter a number from 1 to 120.', 0Dh, 0Ah, '$'
    PROMPT_PWD      DB 'PWD Discount? [1-Yes, 0-No]: $'
    ERR_PWD         DB '[ERROR] Please enter 1 for Yes or 0 for No.', 0Dh, 0Ah, '$'

    SVC_MENU        DB 'Select Service [1-Consult, 2-Dental, 3-Lab, 4-Pharmacy]: $'
    ERR_SVC         DB '[ERROR] Invalid service code. Please enter 1 to 4.', 0Dh, 0Ah, '$'

    MSG_OK_1        DB '[OK] Patient $'
    MSG_OK_SR       DB ' queued (Senior Citizen Discount Flag: ACTIVE).', 0Dh, 0Ah, '$'
    MSG_OK_PWD      DB ' queued (PWD Discount Flag: ACTIVE).', 0Dh, 0Ah, '$'
    MSG_OK_REG      DB ' queued (Senior/PWD Discount Flag: NONE).', 0Dh, 0Ah, '$'

    ; Strings for Option 2 (View Current Patient Queue)
    QUEUE_LINE      DB '==========================================================', 0Dh, 0Ah, '$'
    QUEUE_DASH      DB '----------------------------------------------------------', 0Dh, 0Ah, '$'
    QUEUE_TITLE     DB '                  CURRENT PATIENT QUEUE                   ', 0Dh, 0Ah, '$'
    QUEUE_HDR       DB 'ID    PATIENT NAME        AGE   SERVICE       STATUS', 0Dh, 0Ah, '$'
    MSG_QUEUE_EMPTY DB '  [INFO] No patients currently in the queue.', 0Dh, 0Ah, '$'

    ; Fixed-width (14-char) service labels for aligned queue table columns
    SVC_COL_1       DB 'Consultation  $'
    SVC_COL_2       DB 'Dental Care   $'
    SVC_COL_3       DB 'Lab Diag.     $'
    SVC_COL_4       DB 'Pharmacy Only $'

    ; Trimmed service labels for billing display
    SVC_NAME_1      DB 'Consultation$'
    SVC_NAME_2      DB 'Dental Care$'
    SVC_NAME_3      DB 'Lab Diag.$'
    SVC_NAME_4      DB 'Pharmacy Only$'

    STATUS_WAIT     DB 'WAITING$'
    STATUS_SERVED   DB 'SERVED$'

    ; Strings for Option 3 (Dispense Medicine & Process Billing)
    MSG_BILL_CANCEL DB '[INFO] Billing cancelled.', 0Dh, 0Ah, '$'
    ERR_NOT_FOUND   DB '[ERROR] Patient ID not found.', 0Dh, 0Ah, '$'
    ERR_SERVED      DB '[ERROR] Patient has already been billed (SERVED).', 0Dh, 0Ah, '$'

    MSG_PAT_INFO    DB 'Patient: $'
    MSG_SVC_SEP     DB ' | Service: $'
    MSG_OPEN_PAR    DB ' ($'
    MSG_CLOSE_PAR   DB ')', 0Dh, 0Ah, '$'

    PHARM_HDR       DB 0Dh, 0Ah, '--- PHARMACY DISPENSING ---', 0Dh, 0Ah, '$'
    MED_STOCK_SEP   DB ') | Stock: $'
    PROMPT_MED      DB 'Select Medicine Code (1-4, or 0 for None): $'
    ERR_MED_CODE    DB '[ERROR] Invalid medicine code. Enter 0 to 4.', 0Dh, 0Ah, '$'
    ERR_OUT_STOCK   DB '[ERROR] Selected medicine is out of stock.', 0Dh, 0Ah, '$'

    PROMPT_QTY      DB 'Enter Quantity to Dispense (0 for None): $'
    ERR_QTY_INV     DB '[ERROR] Invalid quantity. Enter a valid number.', 0Dh, 0Ah, '$'
    ERR_NO_STOCK    DB '[ERROR] Insufficient stock. Available: $'

    BILL_DASH       DB 0Dh, 0Ah, '----------------------------------------', 0Dh, 0Ah, '$'
    BILL_DASH_ONLY  DB '----------------------------------------', 0Dh, 0Ah, '$'
    BILL_TITLE      DB '         CLINIC & PHARMACY BILL         ', 0Dh, 0Ah, '$'
    BILL_EQ         DB '========================================', 0Dh, 0Ah, '$'
    LBL_BILL_ID     DB 'Patient ID      : $'
    LBL_BILL_NAME   DB 'Patient Name    : $'
    LBL_BILL_SVC    DB 'Service Charge  : $'
    LBL_BILL_MED    DB 'Medicine Charge : $'
    LBL_MED_X       DB '  ($'
    LBL_MED_MUL     DB ' x $'
    LBL_BILL_GROSS  DB 'Gross Total     : $'
    LBL_DISC_SR     DB 'Senior Discount : $'
    LBL_DISC_PWD    DB 'PWD Discount    : $'
    LBL_DISC_NONE   DB 'Discount        : $'
    LBL_DISC_PCT    DB '  (25% OFF)$'
    LBL_BILL_NET    DB 'NET AMOUNT DUE  : $'
    MSG_BILL_OK     DB '[OK] Payment recorded. Patient status updated to SERVED.', 0Dh, 0Ah, '$'

    ; Strings for Option 4 (View / Restock Pharmacy Inventory)
    INV_HDR         DB 0Dh, 0Ah, '=== PHARMACY INVENTORY STATUS ===', 0Dh, 0Ah, '$'
    INV_LOW_TAG     DB ' [LOW STOCK]$'
    INV_OK_TAG      DB ' [OK]$'
    PROMPT_ASK_RST  DB 'Restock a medicine? [1-Yes, 0-Back to Menu]: $'
    ERR_ASK_RST     DB '[ERROR] Enter 1 for Yes or 0 to return to menu.', 0Dh, 0Ah, '$'
    PROMPT_RESTOCK  DB 'Enter Medicine Code (1-4): $'
    ERR_RESTOCK_ID  DB '[ERROR] Invalid selection. Enter 1 to 4.', 0Dh, 0Ah, '$'
    PROMPT_ADD_QTY  DB 'Enter Quantity to Add (1-255): $'
    ERR_ADD_QTY     DB '[ERROR] Invalid quantity. Enter 1 to 255.', 0Dh, 0Ah, '$'
    ERR_STOCK_MAX   DB '[ERROR] Stock would exceed max byte capacity (255).', 0Dh, 0Ah, '$'
    MSG_RESTOCK_OK  DB '[OK] Stock updated. New Stock: $'
    MSG_RESTOCK_RET DB '[INFO] Returning to main menu.', 0Dh, 0Ah, '$'

    ; Strings for Option 5 (Daily Clinic & Pharmacy Summary)
    SUM_HDR         DB 0Dh, 0Ah, '=== DAILY CLINIC & SALES SUMMARY ===', 0Dh, 0Ah, '$'
    LBL_SUM_REG     DB 'Total Patients Registered : $'
    LBL_SUM_SERVED  DB 'Patients Served & Billed  : $'
    LBL_SUM_WAIT    DB 'Patients Still Waiting    : $'
    LBL_SUM_UNITS   DB 'Remaining Stock Units     : $'
    LBL_SUM_VAL     DB 'Remaining Stock Value     : $'
    LBL_SUM_REV     DB 'TOTAL DAILY REVENUE       : $'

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
    JE REG_NAME_EMPTY

    ; Require at least one letter (A-Z or a-z) to reject numbers-only or spaces-only names
    XOR CH, CH
    LEA SI, NAME_BUF+2
REG_CHK_LETTER:
    MOV AL, [SI]
    CMP AL, 'A'
    JB REG_NEXT_CHAR
    CMP AL, 'Z'
    JBE REG_AGE_PROMPT
    CMP AL, 'a'
    JB REG_NEXT_CHAR
    CMP AL, 'z'
    JBE REG_AGE_PROMPT
REG_NEXT_CHAR:
    INC SI
    LOOP REG_CHK_LETTER

    LEA DX, ERR_NAME_ALPHA
    CALL PRINT_STR
    JMP REG_NAME_PROMPT

REG_NAME_EMPTY:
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
    CMP CX, NAME_SIZE - 1
    JBE REG_NAME_LEN_OK     
    MOV CX, NAME_SIZE - 1   
REG_NAME_LEN_OK:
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
; Loops through parallel arrays from index 0 to PAT_COUNT - 1 and prints each
; patient's ID, Name (20-byte slot), Age, Service, and Status (WAITING/SERVED).
VIEW_QUEUE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    ; Print queue table header
    CALL PRINT_NL
    LEA DX, QUEUE_LINE
    CALL PRINT_STR
    LEA DX, QUEUE_TITLE
    CALL PRINT_STR
    LEA DX, QUEUE_LINE
    CALL PRINT_STR
    LEA DX, QUEUE_HDR
    CALL PRINT_STR
    LEA DX, QUEUE_DASH
    CALL PRINT_STR

    ; Show info message if no patients are registered yet
    CMP PAT_COUNT, 0
    JNE VQ_START
    LEA DX, MSG_QUEUE_EMPTY
    CALL PRINT_STR
    JMP VQ_FOOTER

VQ_START:
    XOR BX, BX              ; BX = current patient index (0 .. PAT_COUNT - 1)

VQ_LOOP:
    ; 1. Print Patient ID from word array (offset SI = BX * 2)
    MOV SI, BX
    SHL SI, 1
    MOV AX, PAT_IDS[SI]
    CALL PRINT_NUM
    MOV CX, 2               ; 4-digit ID + 2 spaces = 6-char column
    CALL PRINT_SPACES

    ; 2. Print Patient Name from 20-byte slot (offset SI = BX * NAME_SIZE)
    MOV AX, BX
    MOV CL, NAME_SIZE
    MUL CL                  ; AX = BX * 20
    MOV SI, AX
    MOV CX, NAME_SIZE       ; Print all 20 columns; replace trailing '$' with space

VQ_NAME_LOOP:
    MOV DL, PAT_NAMES[SI]
    CMP DL, '$'
    JNE VQ_NAME_CHR
    MOV DL, ' '             ; Pad remaining slot bytes with spaces for alignment
VQ_NAME_CHR:
    MOV AH, 02h
    INT 21h
    INC SI
    LOOP VQ_NAME_LOOP

    ; 3. Print Patient Age from byte array and pad column to width 6
    XOR AX, AX
    MOV AL, PAT_AGE[BX]
    CALL PRINT_NUM
    MOV CX, 5               ; 1-digit age needs 5 trailing spaces
    CMP AL, 10
    JB VQ_AGE_PAD
    DEC CX                  ; 2-digit age needs 4 trailing spaces
    CMP AL, 100
    JB VQ_AGE_PAD
    DEC CX                  ; 3-digit age needs 3 trailing spaces
VQ_AGE_PAD:
    CALL PRINT_SPACES

    ; 4. Print fixed-width Service label (14 chars)
    MOV AL, PAT_SERVICE[BX]
    CALL PRINT_SVC_COL

    ; 5. Print Status (0 = WAITING, 1 = SERVED)
    CMP PAT_STATUS[BX], 0
    JNE VQ_IS_SERVED
    LEA DX, STATUS_WAIT
    JMP VQ_PRINT_STAT
VQ_IS_SERVED:
    LEA DX, STATUS_SERVED
VQ_PRINT_STAT:
    CALL PRINT_STR
    CALL PRINT_NL

    ; Advance to next patient; use inverted jump + near JMP for safe range
    INC BX
    CMP BL, PAT_COUNT
    JAE VQ_FOOTER           ; Stop when BX reaches PAT_COUNT
    JMP VQ_LOOP

VQ_FOOTER:
    LEA DX, QUEUE_LINE
    CALL PRINT_STR

    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
VIEW_QUEUE ENDP

; Option 3: Dispense Medicine & Bill Patient (Person 2)
; Searches for a WAITING patient by ID, looks up the base service fee from
; SERVICE_FEES, optionally dispenses medicine (checking & deducting MED_STOCK[DI]
; and multiplying Quantity * MED_PRICES[SI]), applies a 25% Senior/PWD discount
; via SHR AX, 2, marks patient SERVED, and adds Net Amount to DAILY_REVENUE.
PROCESS_BILLING PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    ; Check if there are any patients in the queue
    CMP PAT_COUNT, 0
    JNE BILL_ID_PROMPT
    CALL PRINT_NL
    LEA DX, MSG_QUEUE_EMPTY
    CALL PRINT_STR
    JMP BILL_DONE

    ; Prompt for Patient Queue ID (1001-9999, or 0 to cancel)
BILL_ID_PROMPT:
    LEA DX, PROMPT_ID
    CALL PRINT_STR
    CALL READ_NUM           ; Returns AX = ID, CF = 1 on invalid input
    JC BILL_ID_ERR
    CMP AX, 0
    JE BILL_CANCEL
    CMP AX, 1001
    JB BILL_ID_ERR
    CMP AX, 9999
    JA BILL_ID_ERR

    ; Search PAT_IDS for AX; returns BX = index & CF = 0 if found
    CALL SEARCH_ID
    JNC BILL_CHECK_STAT
    LEA DX, ERR_NOT_FOUND
    CALL PRINT_STR
    JMP BILL_DONE

BILL_ID_ERR:
    LEA DX, ERR_ID
    CALL PRINT_STR
    JMP BILL_ID_PROMPT

BILL_CANCEL:
    LEA DX, MSG_BILL_CANCEL
    CALL PRINT_STR
    JMP BILL_DONE

    ; Reject if patient has already been served/billed
BILL_CHECK_STAT:
    CMP PAT_STATUS[BX], 0
    JE BILL_LOAD_SVC
    LEA DX, ERR_SERVED
    CALL PRINT_STR
    JMP BILL_DONE

    ; Save patient index and look up base service fee
BILL_LOAD_SVC:
    MOV BILL_IDX, BL

    ; Service fee offset: SI = (PAT_SERVICE[BX] - 1) * 2 (word array)
    XOR AX, AX
    MOV AL, PAT_SERVICE[BX]
    DEC AX
    SHL AX, 1
    MOV SI, AX
    MOV AX, SERVICE_FEES[SI]
    MOV BILL_SVC_FEE, AX

    ; Display matched patient name, service, and base fee
    LEA DX, MSG_PAT_INFO
    CALL PRINT_STR
    MOV AX, BX
    MOV CL, NAME_SIZE
    MUL CL                  ; AX = BX * 20 (offset into PAT_NAMES)
    LEA DX, PAT_NAMES
    ADD DX, AX
    CALL PRINT_STR

    LEA DX, MSG_SVC_SEP
    CALL PRINT_STR
    MOV AL, PAT_SERVICE[BX]
    CALL PRINT_SVC_NAME
    LEA DX, MSG_OPEN_PAR
    CALL PRINT_STR
    MOV AX, BILL_SVC_FEE
    CALL PRINT_NUM
    LEA DX, MSG_CLOSE_PAR
    CALL PRINT_STR

    ; Reset medicine billing fields before pharmacy dispensing
    MOV BILL_MED_CODE, 0
    MOV BILL_MED_QTY, 0
    MOV BILL_MED_PRICE, 0
    MOV BILL_MED_SUB, 0

    ; Display available medicines and live stock counts
    CALL PRINT_MED_LIST

    ; Prompt for Medicine Code (1-4, or 0 for None)
BILL_MED_PROMPT:
    LEA DX, PROMPT_MED
    CALL PRINT_STR
    CALL READ_NUM
    JC BILL_MED_ERR
    CMP AX, 4
    JA BILL_MED_ERR
    CMP AX, 0
    JNE BILL_MED_CHECK
    JMP BILL_COMPUTE        ; 0 = No medicine dispensed

BILL_MED_ERR:
    LEA DX, ERR_MED_CODE
    CALL PRINT_STR
    JMP BILL_MED_PROMPT

    ; Validate that selected medicine has available stock (DI = code - 1)
BILL_MED_CHECK:
    MOV BILL_MED_CODE, AL
    DEC AX
    MOV DI, AX              ; DI = 0-based medicine index (0..3)
    CMP MED_STOCK[DI], 0
    JNE BILL_QTY_PROMPT
    LEA DX, ERR_OUT_STOCK
    CALL PRINT_STR
    JMP BILL_MED_PROMPT

    ; Prompt for Quantity and check against MED_STOCK[DI]
BILL_QTY_PROMPT:
    LEA DX, PROMPT_QTY
    CALL PRINT_STR
    CALL READ_NUM
    JC BILL_QTY_INV
    CMP AX, 0
    JNE BILL_QTY_CHECK
    MOV BILL_MED_CODE, 0    ; Quantity 0 treated as no medicine dispensed
    JMP BILL_COMPUTE

BILL_QTY_INV:
    LEA DX, ERR_QTY_INV
    CALL PRINT_STR
    JMP BILL_QTY_PROMPT

BILL_QTY_CHECK:
    XOR CX, CX
    MOV CL, MED_STOCK[DI]   ; CX = available stock for selected medicine
    CMP AX, CX
    JA BILL_NO_STOCK

    ; Deduct quantity from MED_STOCK[DI] and compute Subtotal = Qty * Price
    SUB MED_STOCK[DI], AL
    MOV BILL_MED_QTY, AX

    MOV SI, DI
    SHL SI, 1               ; Word offset into MED_PRICES (DI * 2)
    MOV BX, MED_PRICES[SI]
    MOV BILL_MED_PRICE, BX
    MUL BX                  ; DX:AX = Quantity * MED_PRICES[SI]
    MOV BILL_MED_SUB, AX
    JMP BILL_COMPUTE

BILL_NO_STOCK:
    LEA DX, ERR_NO_STOCK
    CALL PRINT_STR
    MOV AX, CX
    CALL PRINT_NUM
    CALL PRINT_NL
    JMP BILL_QTY_PROMPT

    ; Compute Gross Total, 25% Senior/PWD Discount via SHR AX, 2, and Net Due
BILL_COMPUTE:
    MOV AX, BILL_SVC_FEE
    ADD AX, BILL_MED_SUB    ; Gross Total = Service Fee + Medicine Subtotal
    MOV BILL_GROSS, AX

    XOR BX, BX
    MOV BL, BILL_IDX
    CMP PAT_DISC[BX], 1     ; Check if Senior/PWD discount flag is active
    JNE BILL_NO_DISC
    SHR AX, 2               ; 25% discount = Gross Total / 4
    MOV BILL_DISCOUNT, AX
    JMP BILL_CALC_NET

BILL_NO_DISC:
    MOV BILL_DISCOUNT, 0

BILL_CALC_NET:
    MOV AX, BILL_GROSS
    SUB AX, BILL_DISCOUNT   ; Net Amount Payable = Gross Total - Discount
    MOV BILL_NET, AX

    ; Mark patient as SERVED (1) and accumulate net bill into DAILY_REVENUE
    MOV PAT_STATUS[BX], 1
    ADD DAILY_REVENUE, AX

    ; Print itemized Clinic & Pharmacy Bill receipt
    LEA DX, BILL_DASH
    CALL PRINT_STR
    LEA DX, BILL_TITLE
    CALL PRINT_STR
    LEA DX, BILL_DASH_ONLY
    CALL PRINT_STR

    ; Patient ID (word offset SI = BX * 2)
    LEA DX, LBL_BILL_ID
    CALL PRINT_STR
    MOV SI, BX
    SHL SI, 1
    MOV AX, PAT_IDS[SI]
    CALL PRINT_NUM
    CALL PRINT_NL

    ; Patient Name (byte offset = BX * 20)
    LEA DX, LBL_BILL_NAME
    CALL PRINT_STR
    MOV AX, BX
    MOV CL, NAME_SIZE
    MUL CL
    LEA DX, PAT_NAMES
    ADD DX, AX
    CALL PRINT_STR
    CALL PRINT_NL

    ; Service Charge
    LEA DX, LBL_BILL_SVC
    CALL PRINT_STR
    MOV AX, BILL_SVC_FEE
    CALL PRINT_NUM
    CALL PRINT_NL

    ; Medicine Charge (plus breakdown if medicine was dispensed)
    LEA DX, LBL_BILL_MED
    CALL PRINT_STR
    MOV AX, BILL_MED_SUB
    CALL PRINT_NUM
    CMP BILL_MED_QTY, 0
    JE BILL_MED_NL
    LEA DX, LBL_MED_X
    CALL PRINT_STR
    MOV AX, BILL_MED_QTY
    CALL PRINT_NUM
    LEA DX, LBL_MED_MUL
    CALL PRINT_STR
    MOV AX, BILL_MED_PRICE
    CALL PRINT_NUM
    LEA DX, MSG_CLOSE_PAR
    CALL PRINT_STR
    JMP BILL_SHOW_GROSS
BILL_MED_NL:
    CALL PRINT_NL

    ; Gross Total
BILL_SHOW_GROSS:
    LEA DX, LBL_BILL_GROSS
    CALL PRINT_STR
    MOV AX, BILL_GROSS
    CALL PRINT_NUM
    CALL PRINT_NL

    ; Senior / PWD Discount line
    CMP PAT_DISC[BX], 1
    JNE BILL_SHOW_NO_DISC
    CMP PAT_AGE[BX], 60
    JB BILL_SHOW_PWD
    LEA DX, LBL_DISC_SR
    JMP BILL_SHOW_DISC_VAL
BILL_SHOW_PWD:
    LEA DX, LBL_DISC_PWD
BILL_SHOW_DISC_VAL:
    CALL PRINT_STR
    MOV AX, BILL_DISCOUNT
    CALL PRINT_NUM
    LEA DX, LBL_DISC_PCT
    CALL PRINT_STR
    CALL PRINT_NL
    JMP BILL_SHOW_NET

BILL_SHOW_NO_DISC:
    LEA DX, LBL_DISC_NONE
    CALL PRINT_STR
    MOV AX, 0
    CALL PRINT_NUM
    CALL PRINT_NL

    ; Net Amount Payable and confirmation message
BILL_SHOW_NET:
    LEA DX, BILL_DASH_ONLY
    CALL PRINT_STR
    LEA DX, LBL_BILL_NET
    CALL PRINT_STR
    MOV AX, BILL_NET
    CALL PRINT_NUM
    CALL PRINT_NL
    LEA DX, BILL_EQ
    CALL PRINT_STR
    LEA DX, MSG_BILL_OK
    CALL PRINT_STR

BILL_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PROCESS_BILLING ENDP

; Option 4: View & Restock Pharmacy Inventory
MANAGE_INVENTORY PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

INV_SHOW:
    LEA DX, INV_HDR
    CALL PRINT_STR

    ; Loop BX = 0..3 (byte index), DI = BX * 2 (word offset for prices/pointers)
    XOR BX, BX
    XOR DI, DI
    MOV CX, 4

INV_ROW_LOOP:
    MOV DL, '1'
    ADD DL, BL
    CALL PRINT_INV_ROW
    INC BX
    ADD DI, 2
    LOOP INV_ROW_LOOP

INV_ASK_PROMPT:
    LEA DX, PROMPT_ASK_RST
    CALL PRINT_STR
    CALL READ_NUM
    JC INV_ASK_ERR
    CMP AX, 0
    JE INV_RETURN
    CMP AX, 1
    JE INV_PICK_PROMPT

INV_ASK_ERR:
    LEA DX, ERR_ASK_RST
    CALL PRINT_STR
    JMP INV_ASK_PROMPT

INV_RETURN:
    LEA DX, MSG_RESTOCK_RET
    CALL PRINT_STR
    JMP INV_DONE

INV_PICK_PROMPT:
    LEA DX, PROMPT_RESTOCK
    CALL PRINT_STR
    CALL READ_NUM
    JC INV_PICK_ERR
    CMP AX, 1
    JB INV_PICK_ERR
    CMP AX, 4
    JA INV_PICK_ERR

    DEC AX                  ; convert 1-based code (1..4) to 0-based index (0..3)
    MOV INV_IDX, AX

INV_QTY_PROMPT:
    LEA DX, PROMPT_ADD_QTY
    CALL PRINT_STR
    CALL READ_NUM           ; AX = quantity to add, CF = 1 on invalid/overflow
    JC INV_QTY_ERR          ; jump if non-numeric or > 65535
    CMP AX, 1
    JB INV_QTY_ERR          ; jump if quantity < 1
    CMP AX, 255
    JA INV_QTY_ERR          ; jump if quantity > 255 (byte limit)

    MOV SI, INV_IDX         ; SI = 0-based medicine index (byte offset)
    XOR BX, BX
    MOV BL, MED_STOCK[SI]   ; BX = current stock (zero-extended from byte)
    ADD BX, AX              ; BX = current stock + restock qty (16-bit to detect overflow)
    CMP BX, 255
    JA INV_OVERFLOW         ; jump if new total exceeds byte max (255)

    MOV MED_STOCK[SI], BL   ; store updated stock back into byte array
    LEA DX, MSG_RESTOCK_OK
    CALL PRINT_STR
    XOR AX, AX
    MOV AL, MED_STOCK[SI]
    CALL PRINT_NUM
    CALL PRINT_NL
    JMP INV_SHOW

INV_PICK_ERR:
    LEA DX, ERR_RESTOCK_ID
    CALL PRINT_STR
    JMP INV_PICK_PROMPT

INV_QTY_ERR:
    LEA DX, ERR_ADD_QTY
    CALL PRINT_STR
    JMP INV_QTY_PROMPT

INV_OVERFLOW:
    LEA DX, ERR_STOCK_MAX
    CALL PRINT_STR
    JMP INV_QTY_PROMPT

INV_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
MANAGE_INVENTORY ENDP

PRINT_INV_ROW PROC
    PUSH AX
    PUSH DX

    CALL PRINT_MED_PREFIX

    MOV DX, MED_NAME_PTRS[DI]
    CALL PRINT_STR

    LEA DX, MSG_OPEN_PAR
    CALL PRINT_STR
    MOV AX, MED_PRICES[DI]
    CALL PRINT_NUM

    LEA DX, MED_STOCK_SEP
    CALL PRINT_STR
    XOR AX, AX
    MOV AL, MED_STOCK[BX]
    CALL PRINT_NUM

    CMP AL, LOW_STOCK_LIM   ; compare remaining stock (AL) against LOW_STOCK_LIM (5)
    JA PIR_OK               ; jump if stock > 5 (OK)
    LEA DX, INV_LOW_TAG     ; stock <= 5 -> flag [LOW STOCK]
    JMP PIR_TAG
PIR_OK:
    LEA DX, INV_OK_TAG
PIR_TAG:
    CALL PRINT_STR
    CALL PRINT_NL

    POP DX
    POP AX
    RET
PRINT_INV_ROW ENDP

; Option 5: Daily Clinic & Pharmacy Summary
VIEW_SUMMARY PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV SUM_SERVED, 0
    MOV SUM_WAITING, 0
    MOV SUM_UNITS, 0
    MOV SUM_STOCK_VAL, 0

    ; Tally SERVED vs WAITING across registered patients
    XOR CX, CX
    MOV CL, PAT_COUNT       ; CX = loop count (registered patients)
    CMP CL, 0
    JE SUM_CALC_STOCK       ; jump if no patients registered yet

    XOR BX, BX              ; BX = 0-based patient index (byte offset for PAT_STATUS)
SUM_PAT_LOOP:
    CMP PAT_STATUS[BX], 0   ; 0 = WAITING, 1 = SERVED
    JE SUM_INC_WAIT         ; jump if patient is still waiting
    INC SUM_SERVED
    JMP SUM_PAT_NEXT
SUM_INC_WAIT:
    INC SUM_WAITING
SUM_PAT_NEXT:
    INC BX
    LOOP SUM_PAT_LOOP       ; decrement CX and repeat until all patients counted

SUM_CALC_STOCK:
    ; SI = byte index (0..3), DI = word offset (SI * 2) for MED_PRICES
    MOV CX, 4               ; loop over all 4 medicines
    XOR SI, SI
    XOR DI, DI

SUM_MED_LOOP:
    XOR AX, AX
    MOV AL, MED_STOCK[SI]   ; AX = remaining units of medicine SI
    ADD SUM_UNITS, AX       ; accumulate total remaining units

    MOV DX, MED_PRICES[DI]  ; DX = unit price (word at offset DI = SI * 2)
    MUL DX                  ; DX:AX = stock * price (clobbers DX)
    ADD SUM_STOCK_VAL, AX   ; accumulate low 16 bits into total stock value

    INC SI                  ; next byte index
    ADD DI, 2               ; next word offset
    LOOP SUM_MED_LOOP

    LEA DX, SUM_HDR
    CALL PRINT_STR

    LEA DX, LBL_SUM_REG
    CALL PRINT_STR
    XOR AX, AX
    MOV AL, PAT_COUNT
    CALL PRINT_NUM
    CALL PRINT_NL

    LEA DX, LBL_SUM_SERVED
    CALL PRINT_STR
    MOV AX, SUM_SERVED
    CALL PRINT_NUM
    CALL PRINT_NL

    LEA DX, LBL_SUM_WAIT
    CALL PRINT_STR
    MOV AX, SUM_WAITING
    CALL PRINT_NUM
    CALL PRINT_NL

    LEA DX, LBL_SUM_UNITS
    CALL PRINT_STR
    MOV AX, SUM_UNITS
    CALL PRINT_NUM
    CALL PRINT_NL

    LEA DX, LBL_SUM_VAL
    CALL PRINT_STR
    MOV AX, SUM_STOCK_VAL
    CALL PRINT_NUM
    CALL PRINT_NL

    LEA DX, LBL_SUM_REV
    CALL PRINT_STR
    MOV AX, DAILY_REVENUE
    CALL PRINT_NUM
    CALL PRINT_NL

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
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

; Print CX spaces to align table columns
PRINT_SPACES PROC
    PUSH AX
    PUSH CX
    PUSH DX

    CMP CX, 0
    JE PS_DONE
    MOV DL, ' '
    MOV AH, 02h
PS_LOOP:
    INT 21h
    LOOP PS_LOOP

PS_DONE:
    POP DX
    POP CX
    POP AX
    RET
PRINT_SPACES ENDP

; Print fixed-width (14-char) service name for code in AL (1-4)
PRINT_SVC_COL PROC
    PUSH DX

    CMP AL, 1
    JE PSC_1
    CMP AL, 2
    JE PSC_2
    CMP AL, 3
    JE PSC_3
    LEA DX, SVC_COL_4
    JMP PSC_PRINT
PSC_1:
    LEA DX, SVC_COL_1
    JMP PSC_PRINT
PSC_2:
    LEA DX, SVC_COL_2
    JMP PSC_PRINT
PSC_3:
    LEA DX, SVC_COL_3
PSC_PRINT:
    CALL PRINT_STR

    POP DX
    RET
PRINT_SVC_COL ENDP

; Print trimmed service name for code in AL (1-4)
PRINT_SVC_NAME PROC
    PUSH DX

    CMP AL, 1
    JE PSN_1
    CMP AL, 2
    JE PSN_2
    CMP AL, 3
    JE PSN_3
    LEA DX, SVC_NAME_4
    JMP PSN_PRINT
PSN_1:
    LEA DX, SVC_NAME_1
    JMP PSN_PRINT
PSN_2:
    LEA DX, SVC_NAME_2
    JMP PSN_PRINT
PSN_3:
    LEA DX, SVC_NAME_3
PSN_PRINT:
    CALL PRINT_STR

    POP DX
    RET
PRINT_SVC_NAME ENDP

; Display the 4 pharmacy medicines with unit price and remaining stock
PRINT_MED_LIST PROC
    PUSH AX
    PUSH DX

    LEA DX, PHARM_HDR
    CALL PRINT_STR

    ; Medicine 1: Paracetamol 500mg
    MOV DL, '1'
    CALL PRINT_MED_PREFIX
    LEA DX, MED_NAME_1
    CALL PRINT_STR
    LEA DX, MSG_OPEN_PAR
    CALL PRINT_STR
    MOV AX, MED_PRICES
    CALL PRINT_NUM
    LEA DX, MED_STOCK_SEP
    CALL PRINT_STR
    XOR AX, AX
    MOV AL, MED_STOCK
    CALL PRINT_NUM
    CALL PRINT_NL

    ; Medicine 2: Amoxicillin 500mg
    MOV DL, '2'
    CALL PRINT_MED_PREFIX
    LEA DX, MED_NAME_2
    CALL PRINT_STR
    LEA DX, MSG_OPEN_PAR
    CALL PRINT_STR
    MOV AX, MED_PRICES+2
    CALL PRINT_NUM
    LEA DX, MED_STOCK_SEP
    CALL PRINT_STR
    XOR AX, AX
    MOV AL, MED_STOCK+1
    CALL PRINT_NUM
    CALL PRINT_NL

    ; Medicine 3: Cetirizine 10mg
    MOV DL, '3'
    CALL PRINT_MED_PREFIX
    LEA DX, MED_NAME_3
    CALL PRINT_STR
    LEA DX, MSG_OPEN_PAR
    CALL PRINT_STR
    MOV AX, MED_PRICES+4
    CALL PRINT_NUM
    LEA DX, MED_STOCK_SEP
    CALL PRINT_STR
    XOR AX, AX
    MOV AL, MED_STOCK+2
    CALL PRINT_NUM
    CALL PRINT_NL

    ; Medicine 4: Vitamin C 500mg
    MOV DL, '4'
    CALL PRINT_MED_PREFIX
    LEA DX, MED_NAME_4
    CALL PRINT_STR
    LEA DX, MSG_OPEN_PAR
    CALL PRINT_STR
    MOV AX, MED_PRICES+6
    CALL PRINT_NUM
    LEA DX, MED_STOCK_SEP
    CALL PRINT_STR
    XOR AX, AX
    MOV AL, MED_STOCK+3
    CALL PRINT_NUM
    CALL PRINT_NL

    POP DX
    POP AX
    RET
PRINT_MED_LIST ENDP

; Print "<DL>. " prefix for numbered medicine list rows
PRINT_MED_PREFIX PROC
    PUSH AX
    PUSH DX

    MOV AH, 02h
    INT 21h
    MOV DL, '.'
    INT 21h
    MOV DL, ' '
    INT 21h

    POP DX
    POP AX
    RET
PRINT_MED_PREFIX ENDP

END MAIN
