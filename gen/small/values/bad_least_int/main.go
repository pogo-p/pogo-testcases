// want: hangs

package main

import (
	"math"
	"os"
	"os/signal"
	"syscall"
)

type top struct{ best int }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	t := &top{best: math.MinInt}
	<-sig
	if 5 > t.best {
		select {}
	}
}
