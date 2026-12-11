 timestamp=$(date +%Y%m%d-%H%M%S)
 mkdir -p ~/audio-config-backup/$timestamp
 for f in ~/.config/pipewire ~/.config/wireplumber ~/.config/pulse ~/.asoundrc ~/.pulse* ~/.pulse; do
   [ -e "f" ] mv "f" ~/audio-config-backup/$timestamp/
 done
 echo "Backed up user audio config to ~/audio-config-backup/$timestamp"
