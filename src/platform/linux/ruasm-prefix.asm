IMAGE_VA equ 0x400000
; 1048576 bits cover every line in the 1048575-byte source limit.
file_start:
db 127,69,76,70,2,1,1,0,0,0,0,0,0,0,0,0,2,0,62,0,1,0,0,0
db ((cli_start-file_start+IMAGE_VA)>>0)&255,((cli_start-file_start+IMAGE_VA)>>8)&255,((cli_start-file_start+IMAGE_VA)>>16)&255,((cli_start-file_start+IMAGE_VA)>>24)&255,((cli_start-file_start+IMAGE_VA)>>32)&255,((cli_start-file_start+IMAGE_VA)>>40)&255,((cli_start-file_start+IMAGE_VA)>>48)&255,((cli_start-file_start+IMAGE_VA)>>56)&255,64,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
db 0,0,0,0,64,0,56,0,1,0,64,0,0,0,0,0,1,0,0,0,7,0,0,0
db 0,0,0,0,0,0,0,0,0,0,64,0,0,0,0,0,0,0,64,0,0,0,0,0
db ((file_end-file_start)>>0)&255,((file_end-file_start)>>8)&255,((file_end-file_start)>>16)&255,((file_end-file_start)>>24)&255,((file_end-file_start)>>32)&255,((file_end-file_start)>>40)&255,((file_end-file_start)>>48)&255,((file_end-file_start)>>56)&255,((file_end-file_start+0x5000000)>>0)&255,((file_end-file_start+0x5000000)>>8)&255,((file_end-file_start+0x5000000)>>16)&255,((file_end-file_start+0x5000000)>>24)&255,((file_end-file_start+0x5000000)>>32)&255,((file_end-file_start+0x5000000)>>40)&255,((file_end-file_start+0x5000000)>>48)&255,((file_end-file_start+0x5000000)>>56)&255,0,16,0,0,0,0,0,0

; RUASM 1.4.0-alpha1 self-hosting core. Source via the native CLI below (stdin path is legacy).
; Multi-scan layout: symbol/EQU convergence, monotonic short-branch relaxation, final emission.
; Symbol table (2048 entries), integer expressions (+ - << >> & | parentheses),
; DB, integer ISA subset, JMP/JE/JNE short/near relaxation and CALL rel32.
; The compiler is built through predecessor, transition and fixed-point stages.

; Runtime memory map, offsets from input_buffer. The image reserves
; 0x5000000 bytes of BSS; pages are committed only when touched.
; The first 0x10000 bytes after input_buffer hold the platform suffix image,
; so the runtime map starts at bss.
bss equ input_buffer+0x010000
; 0x000000 line/token scratch and 4 MiB output image
line_buffer equ bss+0x000000
token_buffer equ bss+0x001000
output_buffer equ bss+0x002000
label_table equ bss+0x402000
; 0x416000 label-table cycle snapshots, then the 1 MiB source buffer
branch_cycle_snapshot_a equ bss+0x436000
branch_cycle_snapshot_b equ bss+0x43a000
branch_short_map equ bss+0x440000
branch_forced_map equ bss+0x460000
; 0x480000 one MiB source text
temp_path equ bss+0x580000
number_buffer equ bss+0x581000
time_start equ bss+0x582000
time_end equ bss+0x582010
cli_state equ bss+0x583000
default_output_path equ bss+0x584000
op1 equ bss+0x585000
op2 equ bss+0x585040
op_misc equ bss+0x585080
op3 equ bss+0x585100
sym_buffer equ bss+0x586000
name_buffer equ bss+0x586100
regbuf equ bss+0x586200
; Scalar state block.
equ_source equ bss+0x587000
equ_changed equ bss+0x587008
equ_iterations equ bss+0x587010
diag_line equ bss+0x587018
diag_column equ bss+0x587020
branch_short_count equ bss+0x587028
expr_unresolved equ bss+0x587030
diag_code equ bss+0x587038
diag_symbol_column equ bss+0x587040
branch_layout_shrink equ bss+0x587048
branch_cycle_history equ bss+0x587050
branch_cycle_size_a equ bss+0x587058
branch_cycle_size_b equ bss+0x587060
branch_cycle_short_a equ bss+0x587068
branch_cycle_short_b equ bss+0x587070
branch_cycle_count_a equ bss+0x587078
branch_cycle_count_b equ bss+0x587080
branch_cycle_words_a equ bss+0x587228
branch_cycle_words_b equ bss+0x587230
line_source_pointer equ bss+0x587088
line_source_number equ bss+0x587090
equ_reverse_index equ bss+0x587098
equ_saved_r12 equ bss+0x5870a0
equ_saved_r14 equ bss+0x5870a8
equ_graph_capture equ bss+0x5870b0
equ_graph_owner equ bss+0x5870b8
equ_graph_built equ bss+0x5870c0
equ_graph_index equ bss+0x5870c8
equ_graph_i equ bss+0x5870d0
equ_graph_j equ bss+0x5870d8
equ_graph_target equ bss+0x5870e0
equ_graph_found equ bss+0x5870e8
equ_graph_equ_count equ bss+0x5870f0
equ_graph_order_count equ bss+0x5870f8
equ_graph_order_index equ bss+0x587100
symbol_found_index equ bss+0x587108
symbol_found_saved_rbx equ bss+0x587110
equ_graph_saved_entry equ bss+0x587118
ir_count equ bss+0x587120
ir_cursor equ bss+0x587128
ir_current_meta equ bss+0x587130
ir_active equ bss+0x587138
ir_source_base equ bss+0x587140
ir_offset equ bss+0x587148
operand_ir_slot equ bss+0x587150
operand_source_offset equ bss+0x587158
operand_token_length equ bss+0x587160
expr_ast_enabled equ bss+0x587168
expr_ast_depth equ bss+0x587170
expr_ast_count equ bss+0x587178
expr_ast_build_sp equ bss+0x587180
expr_ast_start_id equ bss+0x587188
expr_ast_target equ bss+0x587190
expr_ast_temp_ptr equ bss+0x587198
expr_ast_temp_len equ bss+0x5871a0
expr_ast_temp_op equ bss+0x5871a8
expr_ast_eval_start equ bss+0x5871b0
expr_ast_eval_end equ bss+0x5871b8
expr_ast_eval_index equ bss+0x5871c0
expr_ast_eval_sp equ bss+0x5871c8
expr_ast_eval_source equ bss+0x5871d0
expr_ast_eval_symbol_len equ bss+0x5871d8
expr_ast_eval_value equ bss+0x5871e0
expr_ast_temp_left equ bss+0x5871e8
expr_ast_temp_right equ bss+0x5871f0
expr_ast_eval_symbol_entry equ bss+0x5871f8
expr_ast_name_used equ bss+0x587200
expr_ast_generic_mode equ bss+0x587208
expr_ast_generic_cached equ bss+0x587210
ir_needs_layout equ bss+0x587218
; The 8-byte slot immediately after ir_needs_layout is used as the zero-displacement branch fast-path proof flag.
; 2048-entry EQU metadata and a 2048x2048-bit dependency matrix.
equ_line_ptrs equ bss+0x588000
equ_line_numbers equ bss+0x58c000
expr_ast_build_stack equ bss+0x590000
expr_ast_eval_stack equ bss+0x598000
expr_ast_build_base equ bss+0x5a0000
equ_graph_bits equ bss+0x5aa000
; Reuse the dependency-matrix scratch after graph sorting for exact branch-cycle snapshots.
branch_cycle_map_a equ bss+0x5aa000
branch_cycle_map_b equ bss+0x5ca000
equ_graph_counts equ bss+0x62a000
equ_graph_remaining equ bss+0x62e000
equ_graph_order equ bss+0x632000
equ_graph_done equ bss+0x636000
; 256 symbol-hash buckets and 2048 collision links.
symbol_buckets equ bss+0x638000
symbol_links equ bss+0x63a000
; One 8-byte Statement IR v4 record per physical line.
statement_ir equ bss+0x640000
typed_operand_ir equ bss+0xe40000
typed_expr_meta_ir equ bss+0x1e40000
expression_ast_ir equ bss+0x2e40000
expression_ast_names equ bss+0x3e40000
generic_expr_meta equ bss+0x4640000
; Sparse list of touched short-branch map words; the listed map prevents duplicates.

_start:
 db 0xfc                         ; cld
 mov rax,0
 mov rdi,0
 mov rsi,bss+0x480000+IMAGE_VA
 mov rdx,0x100000
 syscall
 cmp rax,0
 je finish_output
 cmp rax,0x100000
 je input_error
 mov r12,bss+0x480000+IMAGE_VA
 mov rbx,equ_source+IMAGE_VA
 mov [rbx],r12
 mov r13,r12
 add r13,rax                    ; input end
 mov r14,output_buffer+IMAGE_VA ; output cursor
 mov rbx,diag_line+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 mov rbp,state_base+IMAGE_VA
 xor rax,rax
 mov [rbp+0],rax
 mov [rbp+8],rax
 mov [rbp+16],rax
 call build_statement_ir

main_loop:
 mov rbx,ir_cursor+IMAGE_VA
 mov rax,[rbx]
 mov rdx,ir_count+IMAGE_VA
 mov rcx,[rdx]
 cmp rax,rcx
 je pass_done
 call get_ir_line
 mov rbx,ir_current_meta+IMAGE_VA
 mov rax,[rbx]
 db 0x48,0x25,0xff,0x00,0x00,0x00
 cmp rax,0
 je main_loop_advance
 mov rsi,line_buffer+IMAGE_VA
 call process_line
main_loop_advance:
 mov rbx,ir_cursor+IMAGE_VA
 mov rax,[rbx]
 add rax,1
 mov [rbx],rax
 jmp main_loop

pass_done:
 mov rbx,ir_needs_layout+IMAGE_VA
 mov rax,[rbx]
 cmp rax,0
 je finish_file
 mov rax,[rbp+0]
 cmp rax,0
 je pass_zero_done
 cmp rax,2
 je pass_resolve_done
 jmp second_pass_done

; Pass 0 creates the initial symbol table. Pass 2 repeatedly recalculates
; labels and EQU values until both addresses and values reach a fixed point.
pass_zero_done:
 mov rax,2
 mov [rbp+0],rax
 xor rax,rax
 mov rbx,equ_changed+IMAGE_VA
 mov [rbx],rax
 mov rbx,equ_iterations+IMAGE_VA
 mov [rbx],rax
 mov rbx,equ_graph_built+IMAGE_VA
 mov [rbx],rax
 jmp pass_resolve_restart

pass_resolve_done:
 mov rbx,equ_changed+IMAGE_VA
 mov rax,[rbx]
 cmp rax,0
 je pass_resolve_stable
 mov rbx,ir_offset+IMAGE_VA
 mov rax,[rbx]
 mov rbx,equ_graph_equ_count+IMAGE_VA
 mov rdx,[rbx]
 add rax,rdx
 cmp rax,0
 je pass_resolve_stable
 xor rax,rax
 mov rbx,equ_changed+IMAGE_VA
 mov [rbx],rax
 mov rbx,equ_iterations+IMAGE_VA
 mov rax,[rbx]
 add rax,1
 mov rbx,equ_iterations+IMAGE_VA
 mov [rbx],rax
 cmp rax,2048
 je syntax_error
 ; Freeze only when the exact two-cycle detector confirms a repeated layout.
 call branch_cycle_check
 cmp rax,1
 jne pass_resolve_restart
pass_freeze_short:
 ; At pass completion diag_line is the physical source-line count.
 ; Scan only the bitmap words that can contain a line from this source.
 mov rbx,diag_line+IMAGE_VA
 mov rcx,[rbx]
 db 72,193,233,6
 add rcx,1
 mov rsi,branch_short_map+IMAGE_VA
 mov rdi,branch_forced_map+IMAGE_VA
branch_freeze_short_loop:
 mov rax,[rsi]
 mov rdx,[rdi]
 db 72,9,194
 mov [rdi],rdx
 xor rax,rax
 mov [rsi],rax
 add rsi,8
 add rdi,8
 sub rcx,1
 jne branch_freeze_short_loop
 mov rbx,branch_short_count+IMAGE_VA
 mov [rbx],rax
 mov rbx,branch_cycle_history+IMAGE_VA
 mov [rbx],rax
 mov rbx,equ_changed+IMAGE_VA
 mov rax,1
 mov [rbx],rax
pass_resolve_restart:
 mov rbx,ir_needs_layout+8+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 mov rbx,branch_layout_shrink+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 mov rbx,ir_offset+IMAGE_VA
 mov [rbx],rax
 mov rbx,diag_line+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 mov rbx,equ_source+IMAGE_VA
 mov r12,[rbx]
 mov rbx,ir_cursor+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 mov r14,output_buffer+IMAGE_VA
 xor rax,rax
 mov [rbp+8],rax
 call resolve_equ_graph
 ; EQU replay updates the diagnostic line. Restore physical source-line
 ; numbering before branch relaxation and final emission.
 mov rbx,diag_line+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 ; The dependency-first EQU pass supplies current values. The forward source
 ; scan remains authoritative for labels, layout and branch relaxation.
 mov rbx,equ_changed+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 jmp main_loop

pass_resolve_stable:
 mov rbx,label_table+IMAGE_VA
 xor rcx,rcx
 mov rdx,[rbp+16]
pass_equ_status_scan:
 cmp rcx,rdx
 je pass_equ_status_ready
 mov rax,[rbx+72]
 cmp rax,2
 je syntax_error
 add rbx,80
 add rcx,1
 jmp pass_equ_status_scan
pass_equ_status_ready:
 ; Fast path proof: no EQU, no expression symbols, no near/previously-short
 ; branches, at least one newly-shortened branch, and all rel8 values are zero.
 mov rbx,equ_graph_equ_count+IMAGE_VA
 mov rax,[rbx]
 mov rbx,ir_needs_layout+8+IMAGE_VA
 mov rdx,[rbx]
 or rax,rdx
 mov rbx,branch_short_count+IMAGE_VA
 mov rdx,[rbx]
 mov rcx,1
 cmp rdx,0
 cmove rax,rcx
 cmp rax,0
 mov rax,1
 mov rbx,ir_needs_layout+8+IMAGE_VA
 mov rdx,2
 cmove rax,rdx
 mov [rbx],rax
 cmp rax,2
 je finish_file
 mov rbx,diag_line+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 mov rax,[rbp+8]
 mov [rbp+80],rax
 mov rax,1
 mov [rbp+0],rax
 xor rax,rax
 mov [rbp+8],rax
 mov rbx,equ_source+IMAGE_VA
 mov r12,[rbx]
 mov rbx,ir_cursor+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 mov r14,output_buffer+IMAGE_VA
 jmp main_loop
second_pass_done:
 mov rax,[rbp+8]
 mov rdx,[rbp+80]
 cmp rax,rdx
 jne second_pass_layout_retry
 jmp finish_file
second_pass_layout_retry:
 ; Final encoding can reveal a size-dependent expression whose value changed
 ; when labels settled. Re-enter layout instead of reporting a false syntax error.
 mov rbx,equ_changed+IMAGE_VA
 mov rax,1
 mov [rbx],rax
 mov rax,2
 mov [rbp+0],rax
 xor rax,rax
 mov [rbp+8],rax
 mov rbx,diag_line+IMAGE_VA
 mov [rbx],rax
 mov rbx,equ_source+IMAGE_VA
 mov r12,[rbx]
 mov rbx,ir_cursor+IMAGE_VA
 xor rax,rax
 mov [rbx],rax
 mov r14,output_buffer+IMAGE_VA
 jmp main_loop

finish_output:
 mov rax,1
 mov rdi,1
 mov rsi,output_buffer+IMAGE_VA
 mov rdx,r14
 sub rdx,rsi
 syscall
 mov rax,60
 mov rdi,0
 syscall

input_error:
 mov rbx,cli_state+IMAGE_VA
 mov rax,[rbx+80]
 cmp rax,1
 je input_error_json
 mov rsi,msg_input+IMAGE_VA
 mov rdx,msg_input_end-msg_input
 jmp fail
input_error_json:
 mov rsi,msg_json_input+IMAGE_VA
 mov rdx,msg_json_input_end-msg_json_input
 call write_stderr
 mov rbx,diag_line+IMAGE_VA
 mov rax,[rbx]
 call print_u64
 mov rsi,msg_json_col_null+IMAGE_VA
 mov rdx,msg_json_col_null_end-msg_json_col_null
 call write_stderr
 jmp exit_error
syntax_error:
 ; RSI normally points into the current source line. Report byte columns
 ; only when that pointer is inside line_buffer; otherwise use JSON null.
 mov rax,rsi
 sub rax,line_buffer+IMAGE_VA
 cmp rax,4095
 db 0x0f, 0x97
 db 0xc1                         ; seta cl: outside current source line
 db 0x0f, 0xb6
 db 0xc9                         ; movzx ecx,cl
 cmp rcx,1
 je syntax_column_unknown
 add rax,1
 mov rbx,diag_column+IMAGE_VA
 mov [rbx],rax
 jmp syntax_column_ready
syntax_column_unknown:
 jmp syntax_column_ready
syntax_column_ready:
 mov rbx,cli_state+IMAGE_VA
 mov rax,[rbx+80]
 cmp rax,1
 je syntax_error_json
 mov rbx,diag_code+IMAGE_VA
 mov rax,[rbx]
 cmp rax,1
 je syntax_text_range
 cmp rax,2
 je syntax_text_identifier
 cmp rax,3
 je syntax_text_duplicate
 cmp rax,4
 je syntax_text_undefined
 cmp rax,5
 je syntax_text_symbol_limit
 cmp rax,6
 je syntax_text_output_limit
 cmp rax,7
 je syntax_text_equ_cycle
 mov rsi,msg_syntax+IMAGE_VA
 mov rdx,msg_syntax_end-msg_syntax
 jmp syntax_text_prefix_ready
syntax_text_range:
 mov rsi,msg_text_range+IMAGE_VA
 mov rdx,msg_text_range_end-msg_text_range
 jmp syntax_text_prefix_ready
syntax_text_identifier:
 mov rsi,msg_text_identifier+IMAGE_VA
 mov rdx,msg_text_identifier_end-msg_text_identifier
 jmp syntax_text_prefix_ready
syntax_text_duplicate:
 mov rsi,msg_text_duplicate+IMAGE_VA
 mov rdx,msg_text_duplicate_end-msg_text_duplicate
 jmp syntax_text_prefix_ready
syntax_text_undefined:
 mov rsi,msg_text_undefined+IMAGE_VA
 mov rdx,msg_text_undefined_end-msg_text_undefined
 jmp syntax_text_prefix_ready
syntax_text_symbol_limit:
 mov rsi,msg_text_symbol_limit+IMAGE_VA
 mov rdx,msg_text_symbol_limit_end-msg_text_symbol_limit
 jmp syntax_text_prefix_ready
syntax_text_output_limit:
 mov rsi,msg_text_output_limit+IMAGE_VA
 mov rdx,msg_text_output_limit_end-msg_text_output_limit
 jmp syntax_text_prefix_ready
syntax_text_equ_cycle:
 mov rsi,msg_text_equ_cycle+IMAGE_VA
 mov rdx,msg_text_equ_cycle_end-msg_text_equ_cycle
syntax_text_prefix_ready:
 call write_stderr
 mov rbx,diag_line+IMAGE_VA
 mov rax,[rbx]
 call print_u64
 mov rbx,diag_column+IMAGE_VA
 mov rax,[rbx]
 cmp rax,0
 je syntax_error_text_unknown
 mov rsi,msg_text_column+IMAGE_VA
 mov rdx,msg_text_column_end-msg_text_column
 call write_stderr
 mov rbx,diag_column+IMAGE_VA
 mov rax,[rbx]
 call print_u64
 mov rsi,msg_newline+IMAGE_VA
 mov rdx,msg_newline_end-msg_newline
 call write_stderr
 jmp exit_error
syntax_error_text_unknown:
 mov rsi,msg_text_column_unknown+IMAGE_VA
 mov rdx,msg_text_column_unknown_end-msg_text_column_unknown
 call write_stderr
 mov rsi,msg_newline+IMAGE_VA
 mov rdx,msg_newline_end-msg_newline
 call write_stderr
 jmp exit_error
syntax_error_json:
 mov rbx,diag_code+IMAGE_VA
 mov rax,[rbx]
 cmp rax,1
 je syntax_json_range
 cmp rax,2
 je syntax_json_identifier
 cmp rax,3
 je syntax_json_duplicate
 cmp rax,4
 je syntax_json_undefined
 cmp rax,5
 je syntax_json_symbol_limit
 cmp rax,6
 je syntax_json_output_limit
 cmp rax,7
 je syntax_json_equ_cycle
 mov rsi,msg_json_syntax+IMAGE_VA
 mov rdx,msg_json_syntax_end-msg_json_syntax
 jmp syntax_json_prefix_ready
syntax_json_range:
 mov rsi,msg_json_range+IMAGE_VA
 mov rdx,msg_json_range_end-msg_json_range
 jmp syntax_json_prefix_ready
syntax_json_identifier:
 mov rsi,msg_json_identifier+IMAGE_VA
 mov rdx,msg_json_identifier_end-msg_json_identifier
 jmp syntax_json_prefix_ready
syntax_json_duplicate:
 mov rsi,msg_json_duplicate+IMAGE_VA
 mov rdx,msg_json_duplicate_end-msg_json_duplicate
 jmp syntax_json_prefix_ready
syntax_json_undefined:
 mov rsi,msg_json_undefined+IMAGE_VA
 mov rdx,msg_json_undefined_end-msg_json_undefined
 jmp syntax_json_prefix_ready
syntax_json_symbol_limit:
 mov rsi,msg_json_symbol_limit+IMAGE_VA
 mov rdx,msg_json_symbol_limit_end-msg_json_symbol_limit
 jmp syntax_json_prefix_ready
syntax_json_output_limit:
 mov rsi,msg_json_output_limit+IMAGE_VA
 mov rdx,msg_json_output_limit_end-msg_json_output_limit
 jmp syntax_json_prefix_ready
syntax_json_equ_cycle:
 mov rsi,msg_json_equ_cycle+IMAGE_VA
 mov rdx,msg_json_equ_cycle_end-msg_json_equ_cycle
syntax_json_prefix_ready:
 call write_stderr
 mov rbx,diag_line+IMAGE_VA
 mov rax,[rbx]
 call print_u64
 mov rbx,diag_column+IMAGE_VA
 mov rax,[rbx]
 cmp rax,0
 je syntax_error_json_null
 mov rsi,msg_json_column+IMAGE_VA
 mov rdx,msg_json_column_end-msg_json_column
 call write_stderr
 mov rbx,diag_column+IMAGE_VA
 mov rax,[rbx]
 call print_u64
 jmp syntax_error_json_end
syntax_error_json_null:
 mov rsi,msg_json_col_null+IMAGE_VA
 mov rdx,msg_json_col_null_end-msg_json_col_null
 call write_stderr
 jmp exit_error
syntax_error_json_end:
 mov rsi,msg_json_end+IMAGE_VA
 mov rdx,msg_json_end_end-msg_json_end
 call write_stderr
 jmp exit_error
; Diagnostic prefix dispatch lives inline above; no pointer table.
fail:
 call write_stderr
exit_error:
 mov rax,60
 mov rdi,1
 syscall
write_stderr:
 mov rax,1
 mov rdi,2
 syscall
 ret

; Read one source line from [R12,R13) into line_buffer.
