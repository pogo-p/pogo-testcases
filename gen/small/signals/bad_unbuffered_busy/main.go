// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ch := make(chan os.Signal)
	signal.Notify(ch, syscall.SIGTERM)
	time.Sleep(time.Second)
	<-ch
}
