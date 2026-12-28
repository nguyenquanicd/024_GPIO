// gpio_param_chk.sv - legal parameter check of the verification wrapper (REQ-PARAM-003)
// An illegal value or combination of VLSIT-GPIO-SPEC section 8 stops the elaboration of every
// module that holds an instance; tb_gpio_top does.  The RTL has no such check of its own.
// scripts/check_params.py elaborates legal and illegal configurations against it.
module gpio_param_chk #(
  parameter [31:0] PIN_NUM = 8, CNT_EN = 1, DBNC_EN = 1, WAKE_EN = 1, EVT_EN = 1, PM_NUM = 2,
  parameter [31:0] CAP_EN = 1, CAP_W = 8, CAP_DEPTH = 4, CAP_LSB = 0, DOUT_EN = 1, PDMA_NUM = 2,
  parameter [31:0] LOCK_EN = 1, ALT_NUM = 2, SAFE_EN = 1, OCHK_EN = 1, APB_PAR_EN = 1,
  parameter [31:0] CFG_CHK_EN = 1, SYNC_STAGES = 2,
  parameter [31:0] ASIL_TARGET = 0
) ();
  generate
    if (PIN_NUM < 1 || PIN_NUM > 32)  $fatal(1, "GPIO-PARAM PIN_NUM");
    if (CNT_EN > 1)                   $fatal(1, "GPIO-PARAM CNT_EN");
    if (DBNC_EN > 1)                  $fatal(1, "GPIO-PARAM DBNC_EN");
    if (WAKE_EN > 1)                  $fatal(1, "GPIO-PARAM WAKE_EN");
    if (EVT_EN > 1)                   $fatal(1, "GPIO-PARAM EVT_EN");
    if (PM_NUM > 2)                   $fatal(1, "GPIO-PARAM PM_NUM");
    if (CAP_EN > 1)                   $fatal(1, "GPIO-PARAM CAP_EN");
    if (CAP_W != 8 && CAP_W != 16)    $fatal(1, "GPIO-PARAM CAP_W");
    if (CAP_DEPTH != 2 && CAP_DEPTH != 4 && CAP_DEPTH != 8 && CAP_DEPTH != 16)
                                      $fatal(1, "GPIO-PARAM CAP_DEPTH");
    // the sum is formed in 33 bits so that a very large CAP_LSB does not wrap to a legal value
    if (CAP_EN == 1 && {1'b0, CAP_LSB} + {1'b0, CAP_W} > {1'b0, PIN_NUM})
                                      $fatal(1, "GPIO-PARAM CAP_LSB");
    if (DOUT_EN > 1)                  $fatal(1, "GPIO-PARAM DOUT_EN");
    if (PDMA_NUM > 2)                 $fatal(1, "GPIO-PARAM PDMA_NUM");
    if (LOCK_EN > 1)                  $fatal(1, "GPIO-PARAM LOCK_EN");
    if (ALT_NUM > 2)                  $fatal(1, "GPIO-PARAM ALT_NUM");
    if (SAFE_EN > 1)                  $fatal(1, "GPIO-PARAM SAFE_EN");
    if (OCHK_EN > 1)                  $fatal(1, "GPIO-PARAM OCHK_EN");
    if (APB_PAR_EN > 1)               $fatal(1, "GPIO-PARAM APB_PAR_EN");
    if (CFG_CHK_EN > 1)               $fatal(1, "GPIO-PARAM CFG_CHK_EN");
    if (SYNC_STAGES != 2 && SYNC_STAGES != 3) $fatal(1, "GPIO-PARAM SYNC_STAGES");
    if (ASIL_TARGET > 2)              $fatal(1, "GPIO-PARAM ASIL_TARGET");
  endgenerate
endmodule
