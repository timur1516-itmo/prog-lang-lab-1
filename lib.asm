; Системные вызовы
%define SYS_READ  0
%define SYS_WRITE 1
%define SYS_EXIT  60
; Потоки ввода и вывода
%define STDIN     0
%define STDOUT    1
%define STDERR	  2

%define NULL_TERMINATOR 0
%define EOF 0

section .text
global exit
global string_length
global print_string
global print_error
global print_newline
global print_char
global print_int
global print_uint
global string_equals
global read_char
global read_word
global parse_uint
global parse_int
global string_copy
global read_string
; Принимает код возврата и завершает текущий процесс
exit: 
    mov rax, SYS_EXIT
    syscall

; Принимает указатель на нуль-терминированную строку, возвращает её длину
string_length:
    mov rax, rdi        ; Сохранили стартовый адрес
  .counter:
    cmp byte [rdi], NULL_TERMINATOR   ; Проверка на конец строки
    je .end             ; Если конец то выходим
    inc rdi             ; Переходим к следующему символу
    jmp .counter
  .end:
    sub rdi, rax        ; Посчитали длинну
    mov rax, rdi        ; Записали в rax для возврата
    ret

; Принимает указатель на нуль-терминированную строку, выводит её в stdout
print_string:
    push rdi               ; Сохранили rdi, так как он может изменится при вызове функции
    call string_length     ; Посчитали длинну строки (она в rax)

    mov rdx, rax           ; Задали длинну строки
    pop rsi                ; Задали адрес строки
    mov rax, SYS_WRITE     
    mov rdi, STDOUT
    syscall
    ret

; Принимает указатель на нуль-терминированную строку, выводит её в stderr
print_error:
    push rdi               ; Сохранили rdi, так как он может изменится при вызове функции
    call string_length     ; Посчитали длинну строки (она в rax)

    mov rdx, rax           ; Задали длинну строки
    pop rsi                ; Задали адрес строки
    mov rax, SYS_WRITE     
    mov rdi, STDERR
    syscall
    ret

; Переводит строку (выводит символ с кодом 0xA)
print_newline:
    mov rdi, `\n`
    sub rsp, 8          ; Выравниваем указатель стека
    call print_char
    add rsp, 8          ; Вовращаем rsp в исходное состояние
    ret

; Принимает код символа и выводит его в stdout
print_char:
    ; Задали символ
    push rdi
    mov rsi, rsp        

    mov rdx, 1          ; Задали длинну строки
    mov rax, SYS_WRITE
    mov rdi, STDOUT
    syscall
    pop rdi
    ret

; Выводит знаковое 8-байтовое число в десятичном формате 
print_int:
    ; Если число >= 0 то сразу идём на print_uint
    cmp rdi, 0
    jge .go_to_print_uint
    ; напечатали минус
    push rdi
    mov rdi, '-'
    call print_char
    pop rdi
    ; инвертировали число
    neg rdi
    ; пошли печатать как беззнаковое
 .go_to_print_uint:
    sub rsp, 8		; Вырвнивание указателся стека
    call print_uint
    add rsp, 8		; Вовращение rsp в изначальное состояние
    ret

; Выводит беззнаковое 8-байтовое число в десятичном формате 
; Совет: выделите место в стеке и храните там результаты деления
; Не забудьте перевести цифры в их ASCII коды.
print_uint:
    mov rax, rdi    ; rax будем делить и в него же будет попадать частное
    mov r8, 10      ; делитель

    mov rdi, rsp    ; Сохранили адрес начала строки
    sub rsp, 24     ; выделили память для хранения разрядов

    ; Записали нуль-терминатор в конец строки
    dec rdi
    mov byte[rdi], NULL_TERMINATOR

 .loop:
    xor rdx, rdx    ; обнулили для корректного деления
    div r8
    ; задали код символа
    add dl, '0'     
    ; сохранили разряд в стек
    dec rdi
    mov byte[rdi], dl     
    ; проверка на конец деления
    test rax, rax
    jnz .loop
    ; вывели строку
    call print_string
    ; вернули стек наместо и вышли
    add rsp, 24
    ret

; Принимает два указателя на нуль-терминированные строки, возвращает 1 если они равны, 0 иначе
string_equals:
 .cycle:
    mov r10b, byte [rdi]
    cmp r10b, byte [rsi]
    jne .fail

    cmp r10b, NULL_TERMINATOR
    je .ok

    inc rdi
    inc rsi
    jmp .cycle

 .ok:
    mov rax, 1
    ret
 .fail:
    xor rax, rax
    ret

; Читает один символ из stdin и возвращает его. Возвращает 0 если достигнут конец потока
read_char:
    mov rax, SYS_READ
    mov rdi, STDIN
    mov rdx, 1      ; Кол-во символов
    dec rsp         ; выделили память для чтения
    mov rsi, rsp    ; адрес буфера
    syscall

    ; проверили на конец ввода
    cmp rax, EOF
    je .eof

    ; сохранили что ввели и выходим
    mov al, [rsp]
    jmp .end

 .eof:
    xor rax, rax
 .end:
    inc rsp
    ret

; Принимает: адрес начала буфера, размер буфера
; Читает в буфер слово из stdin, пропуская пробельные символы в начале, .
; Пробельные символы это пробел 0x20, табуляция 0x9 и перевод строки 0xA.
; Останавливается и возвращает 0 если слово слишком большое для буфера
; При успехе возвращает адрес буфера в rax, длину слова в rdx.
; При неудаче возвращает 0 в rax
; Эта функция должна дописывать к слову нуль-терминатор
read_word:
    mov r11, rdi    ; указатель на буфер
    xor rdx, rdx    ; счетчик символов
    xor r10b, r10b  ; флаг начала чтения (для пропуска пробелов)
 .cycle:
    ; Сохранили все нужные регистры перед вызовом функции
    push rdx
    push rdi
    push rsi
    push r10
    push r11
    ; Прочитали очередной символ
    call read_char  
    ; Восстановили регистры
    pop r11
    pop r10
    pop rsi
    pop rdi
    pop rdx
    ; Если первый непробельный символ ещё не установлен то проверяем на пробел
    test r10b, r10b
    jnz .check_end
    ; пропускаем пробелы
    cmp al, ' '
    je .cycle
    cmp al, `\t`
    je .cycle
    cmp al, `\n`
    je .cycle
    ; Если символ непробельный то устанавливаем флаг в 1
    mov r10b, 1
    ; Проверка на окончание строки
 .check_end:
    cmp al, EOF
    jz .eof
    cmp al, ' '
    je .eof
    cmp al, `\t`
    je .eof
    cmp al, `\n`
    je .eof
    ; Сохраняем прочитанный символ
 .sim_save:
    mov byte[r11], al
    inc r11
    inc rdx
    ; Проверяем не заполнен ли буфер
    cmp rdx, rsi
    je .overflow
    jmp .cycle
    ; При переполнении выходим
 .overflow:
    xor rax, rax
    ret
    ; Конец строки
 .eof:
    ; Проверка на переполнение
    cmp rdx, rsi
    je .overflow
    ; Записали нуль-терминатор в конец и выходим
    mov byte[r11], NULL_TERMINATOR
    mov rax, rdi
    ret

; Принимает: адрес начала буфера, размер буфера
; Читает в буфер строку из stdin до символа EOF
; Пробельные символы это пробел 0x20, табуляция 0x9 и перевод строки 0xA.
; Останавливается и возвращает 0 если слово слишком большое для буфера
; При успехе возвращает адрес буфера в rax, длину слова в rdx.
; При неудаче возвращает 0 в rax
; Эта функция должна дописывать к слову нуль-терминатор
read_string:
    mov r11, rdi    ; указатель на буфер
    xor rdx, rdx    ; счетчик символов
 .cycle:
    ; Сохранили все нужные регистры перед вызовом функции
    push rdx
    push rdi
    push rsi
    push r11
    sub rsp, 8
    ; Прочитали очередной символ
    call read_char  
    ; Восстановили регистры
    add rsp, 8
    pop r11
    pop rsi
    pop rdi
    pop rdx
    ; Проверка на окончание строки
 .check_end:
    cmp al, EOF
    je .eof
    ; Сохраняем прочитанный символ
 .sim_save:
    mov byte[r11], al
    inc r11
    inc rdx
    ; Проверяем не заполнен ли буфер
    cmp rdx, rsi
    je .overflow
    jmp .cycle
    ; При переполнении выходим
 .overflow:
    xor rax, rax
    ret
    ; Конец строки
 .eof:
    ; Проверка на переполнение
    cmp rdx, rsi
    je .overflow
    ; Записали нуль-терминатор в конец и выходим
    mov byte[r11], NULL_TERMINATOR
    mov rax, rdi
    ret

; Принимает указатель на строку, пытается
; прочитать из её начала беззнаковое число.
; Возвращает в rax: число, rdx : его длину в символах
; rdx = 0 если число прочитать не удалось
parse_uint:
    xor rax, rax
    xor rdx, rdx
    .A:
        ; Если сивол не число переходи в состояние B (выход)
        cmp byte[rdi], '0'
        jb .B
        cmp byte[rdi], '9'
        ja .B
        ; Умножили текущее значение на 10
        push rdx
        mov rdx, 10
        mul rdx
        pop rdx
        ; Добавили новый разряд
        add al, byte[rdi]
        sub al, '0'
        ; Увеличили счётчик разрядов и указатель на строку
        inc rdx
        inc rdi
        jmp .A
    .B:
        ret

; Принимает указатель на строку, пытается
; прочитать из её начала знаковое число.
; Если есть знак, пробелы между ним и числом не разрешены.
; Возвращает в rax: число, rdx : его длину в символах (включая знак, если он был) 
; rdx = 0 если число прочитать не удалось
parse_int:
    sub rsp, 8  ; Уважаем конвенцию (предполагается что она соблюдена везде и перед вызовом функции стек был выронен по 16)
    ; Если чисто отрицательно переходим в состояние minus
    mov al, byte[rdi]
    cmp al, '-'
    je .minus
    ; Раз число >= 0 то читаем как беззнаково и выходим
    call parse_uint
    jmp .ret
 .minus:
    ; Увеличили перевели указатель на символ после минуса и парсим беззнаковое число
    inc rdi
    call parse_uint
    ; Если потерпели неудачу то переходим в состояние fail
    test rdx, rdx
    jz .fail
    ; Инвертируем считанное число и добавляем один к динне (учёт минуса)
    neg rax
    inc rdx
    jmp .ret
 .fail:
    xor rdx, rdx
 .ret:
    add rsp, 8
    ret

; Принимает указатель на строку, указатель на буфер и длину буфера
; Копирует строку в буфер
; Возвращает длину строки если она умещается в буфер, иначе 0
string_copy:
    ;rdi - link to string
    ;rsi - link to bufer
    ;rdx - bufer length

    ; Если буфер сразу нулевой то просто идём в состояние overflow 
    test rdx, rdx
    jz .overflow
    ; инициализировали длинну
    xor rax, rax
 .cycle:
    ; скопировали очередной символ
    mov r10b, byte [rdi]
    mov byte [rsi], r10b
    inc rax
    inc rdi
    inc rsi
    ; Если пришли в нуль-терминатор переходи в состояние completed
    cmp r10b, NULL_TERMINATOR
    je .completed
    ; Если места в буфере больше нет то в состояние overflow
    cmp rdx, rax
    je .overflow

    jmp .cycle

 .overflow:
    xor rax, rax
    ret

 .completed:
    ret

