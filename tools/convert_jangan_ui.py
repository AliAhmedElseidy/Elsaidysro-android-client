#!/usr/bin/env python3
"""Convert the native v1.150 UI textures used by the world HUD."""
from pathlib import Path
from convert_jangan import texture
src=Path('/opt/opensro/repo/.generated/client-public/assets/images/Media_extracted/interface')
out=Path('generated/jangan/ui')
out.mkdir(parents=True,exist_ok=True)
groups={
 'playerminiinfo':['pmi_face','pmi_hp','pmi_mp'],
 'inventory':['int_window_left_up','int_window_mid_up','int_window_right_up',
              'int_window_left_side','int_window_right_side','int_window_left_down',
              'int_window_mid_down','int_window_right_down','int_window_downbox'],
 'minimap':['mm_window','mm_sign_character'],
 'mainpopup':['main_sysbutton_inventory','main_sysbutton_character',
              'main_sysbutton_skill','main_sysbutton_action'],
 'character':['chr_stat_window'],
 'skill':['skl_wnd_box'],
 'chattingwnd':['chat_window']}
for folder,names in groups.items():
 for name in names:
  texture(src/folder/(name+'.texture')).save(out/(name+'.png'))
print('Converted',sum(map(len,groups.values())),'UI textures')
