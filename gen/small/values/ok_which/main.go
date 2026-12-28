// want: exits

package main

import (
	"errors"
	"fmt"
	"os"
	"os/signal"
	"syscall"
)

var errStop, errOther, errLast = errors.New("stop"), errors.New("other"), errors.New("last")

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	err := fmt.Errorf("%5d%% %w, %v and %[4]w", 3, errStop, errOther, errLast)
	<-sig
	if !errors.Is(err, errStop) || errors.Is(err, errOther) || !errors.Is(err, errLast) {
		select {}
	}
}
