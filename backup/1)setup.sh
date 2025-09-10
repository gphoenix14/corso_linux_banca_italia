# Percorso base del laboratorio
BASE=/root/backup_lab
mkdir -p "$BASE"/{data,full,diffs,logs,locks}

# Popola la cartella dati di esempio
echo "file A" > "$BASE/data/a.txt"
echo "file B" > "$BASE/data/b.txt"
mkdir -p "$BASE/data/sub"
echo "file C" > "$BASE/data/sub/c.txt"
