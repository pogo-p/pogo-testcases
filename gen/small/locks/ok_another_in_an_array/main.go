// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

type job struct {
	mu sync.Mutex
	n  int
}

func (j *job) add(some bool) {
	if !some {
		return
	}
	j.mu.Lock()
	defer j.mu.Unlock()
	j.n++
}
func (j *job) slow() { j.mu.Lock(); time.Sleep(1); j.mu.Unlock() }
func (j *job) leaves(some bool) {
	j.mu.Lock()
	if some {
		return
	}
	j.mu.Unlock()
}
func swap(j, k *job) { j.mu.Lock(); j.n++; k.mu.Unlock() }

type holder struct{ j *job }

type list struct {
	id int
	at sync.RWMutex
	j  *job
}

func (l *list) get() *job  { l.at.RLock(); defer l.at.RUnlock(); return l.j }
func (l *list) set(j *job) { l.at.Lock(); defer l.at.Unlock(); l.j = j }
func (l *list) count() (n int) {
	l.at.RLock()
	defer l.at.RUnlock()
	if j := l.j; j != nil {
		j.mu.Lock()
		n = j.n
		j.mu.Unlock()
	}
	return n
}

type kept struct{ ch chan int }

func (k *kept) swap(l *list) {
	if j := l.get(); j != nil {
		j.mu.Lock()
		c := k.ch
		k.ch = make(chan int)
		j.mu.Unlock()
		close(c)
	}
}
func work(l *list, j *job, some bool) {
	ms := new([4]sync.Mutex)
	i := len(os.Args) % 4
	ms[i].Lock()
	ms[i].Unlock()
	j.add(some)
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	l := &list{}
	go func() {
		if j := l.get(); j != nil {
			j.add(true)
		}
	}()
	for ctx.Err() == nil {
		j := &job{}
		l.set(j)
		work(l, j, len(os.Args) > 1)
		l.set(nil)
		time.Sleep(1)
	}
}
