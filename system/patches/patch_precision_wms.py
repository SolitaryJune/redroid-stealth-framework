path = '/home/ubuntu/work/services_smali2/com/android/server/wm/WindowManagerService.smali'
with open(path, 'r') as f:
    content = f.read()

# 1. Patch addWindow
add_start_marker = '    # Bulletproof Hook CITIC dialog window'
add_end_marker = '    :cond_skip_citic_final'

s1 = content.find(add_start_marker)
e1 = content.find(add_end_marker, s1)
if s1 == -1 or e1 == -1:
    raise RuntimeError('addWindow markers not found')
e1 += len(add_end_marker)

new_add_hook = '''    # Bulletproof Hook CITIC dialog window
    if-eqz v13, :cond_skip_citic_final
    iget-object v0, v13, Landroid/view/WindowManager$LayoutParams;->packageName:Ljava/lang/String;
    const-string v1, "com.ecitic.bank.mobile"
    invoke-virtual {v1, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v0
    if-eqz v0, :cond_skip_citic_final

    # Strip FLAG_SECURE (0x2000) ONLY in addWindow (never suppress dialogs here)
    iget v0, v13, Landroid/view/WindowManager$LayoutParams;->flags:I
    const/16 v1, -0x2001
    and-int/2addr v0, v1
    iput v0, v13, Landroid/view/WindowManager$LayoutParams;->flags:I
    :cond_skip_citic_final'''

content = content[:s1] + new_add_hook + content[e1:]

# 2. Patch relayoutWindow
relayout_start_marker = '    # Hook CITIC relayoutWindow'
relayout_end_marker = '    :cond_skip_citic_relayout'

s2 = content.find(relayout_start_marker)
e2 = content.find(relayout_end_marker, s2)
if s2 == -1 or e2 == -1:
    raise RuntimeError('relayoutWindow markers not found')
e2 += len(relayout_end_marker)

new_relayout_hook = '''    # Hook CITIC relayoutWindow
    if-eqz v8, :cond_skip_citic_relayout
    iget-object v0, v8, Landroid/view/WindowManager$LayoutParams;->packageName:Ljava/lang/String;
    const-string v2, "com.ecitic.bank.mobile"
    invoke-virtual {v2, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v0
    if-eqz v0, :cond_skip_citic_relayout

    # Strip FLAG_SECURE (0x2000)
    iget v0, v8, Landroid/view/WindowManager$LayoutParams;->flags:I
    const/16 v2, -0x2001
    and-int/2addr v0, v2
    iput v0, v8, Landroid/view/WindowManager$LayoutParams;->flags:I

    # Check for network diag dialog (type 2, w=880, h=508)
    iget v0, v8, Landroid/view/WindowManager$LayoutParams;->type:I
    const/4 v2, 0x2
    if-ne v0, v2, :cond_skip_citic_relayout

    move/from16 v2, p5
    const/16 v0, 0x370
    if-ne v2, v0, :cond_skip_citic_relayout

    move/from16 v2, p6
    const/16 v0, 0x1fc
    if-ne v2, v0, :cond_skip_citic_relayout

    const-string v0, "WindowManagerHook"
    const-string v2, "CITIC network diag neutralized in relayoutWindow!"
    invoke-static {v0, v2}, Landroid/util/Log;->i(Ljava/lang/String;Ljava/lang/String;)I

    iget v0, v8, Landroid/view/WindowManager$LayoutParams;->flags:I
    or-int/lit8 v0, v0, 0x18
    const/4 v2, -0x3
    and-int/2addr v0, v2
    iput v0, v8, Landroid/view/WindowManager$LayoutParams;->flags:I
    const/4 v0, 0x0
    iput v0, v8, Landroid/view/WindowManager$LayoutParams;->width:I
    iput v0, v8, Landroid/view/WindowManager$LayoutParams;->height:I
    const/4 v0, 0x0
    iput v0, v8, Landroid/view/WindowManager$LayoutParams;->alpha:F
    const/16 v0, -0x2710
    iput v0, v8, Landroid/view/WindowManager$LayoutParams;->x:I
    iput v0, v8, Landroid/view/WindowManager$LayoutParams;->y:I
    const/4 v0, 0x0
    move/from16 p5, v0
    move/from16 p6, v0
    const/16 v0, 0x8
    move/from16 p7, v0
    move v9, v0
    :cond_skip_citic_relayout'''

content = content[:s2] + new_relayout_hook + content[e2:]

with open(path, 'w') as f:
    f.write(content)

print('Precision hooks patched successfully!')
