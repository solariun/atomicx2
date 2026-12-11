

/**
 * @file atomicx.h
 * @brief AtomicX Library Header
 *
 * This file contains the definitions and declarations for the AtomicX library.
 * AtomicX is designed to provide a lightweight threading and synchronization
 * mechanism suitable for small microprocessors, such as AVR, which have limited
 * C++ standard library support. Also support for Arduino and other embedded
 * systems and operating systems like FreeRTOS, windows, and Linux and macOS.
 *
 * @note The use of old-style includes and certain object handling methods is 
 * due to the need for compatibility with simple and small microprocessors. 
 * These microprocessors, like AVR, often do not support the full C++ Standard 
 * Library (STL). To address this, some STL functionalities have been ported 
 * to ensure synchronization support and compatibility with build systems that 
 * do not support the full STL.
 *
 * @version 2.0.0.proto
 * @date __TIMESTAMP__
 *
 * @section License
 * Licensed under the MIT License.
 *
 * @section Author
 * Gustavo Campos lgustavocampos@gmail.com
 */

#ifndef ATOMICX_H
#define ATOMICX_H

#include <setjmp.h>

#include <stddef.h>
#include <stdio.h>
#ifndef ARDUINO   // POSIX only; on the Due its link() clashes with the core's syscalls.h (A28)
#include <unistd.h>
#endif
#include <stdint.h>
#include <stdlib.h>
#include <setjmp.h>
#include <string.h>

/* Official version */
#define ATOMICX_VERSION "2.0.0.proto"
#define ATOMIC_VERSION_LABEL "AtomicX v" ATOMICX_VERSION " built at " __TIMESTAMP__

namespace ax {

#define ATIMICX_SYS_CHANEL 255

    class thread;

    using time = uint32_t;
    using ref = size_t;

#ifdef ARDUINO
    // avr-libc has no ssize_t (POSIX); in ax, so it never clashes with one the core or a library defines
    using ssize_t = int32_t;
#endif

    // Those functions MUST be 
    // implemented by the user
    time getTick();
    void sleepTicks(time nsleep);

    enum class State : uint8_t
    {

        READY = 0,
        NOW,
        RUNNING,
        SLEEPING,
        WAITING,
        NOTIFY,
        TERMINATED
    };

    class timeout
    {
        public:
            timeout();
            timeout(time duration);
            bool hasExpired() const;
            bool forever() const;
            bool isForever() const;
            void reset(time duration);
            ssize_t getRemainingTime() const;
            ssize_t getRemainingTime(time tm_now) const;

            bool operator >(const timeout& other) const;
  
            bool operator <(const timeout& other) const;
  
            bool operator >=(const timeout& other) const;

            bool operator <=(const timeout& other) const;

            bool operator ==(const timeout& other) const;

            bool operator !=(const timeout& other) const;

            bool operator()() const;
            
            explicit operator bool() const;

            explicit operator time() const;

            explicit operator ssize_t() const;

            timeout& operator =(time target);

        private:
            time _target;
            bool _forever;
    };

    struct message
    {
        size_t attribute;
        size_t value;
    };

    class auto_obj_list
    {
        public:
            struct item
            {
                item() = delete;
                
                item(auto_obj_list& parent);
                
                ~item();

                item* getNextItem(item* current) const;
                item* getPrevItem(item* current) const;

            protected:
                friend class auto_obj_list;

                item* next = nullptr;
                item* prev = nullptr;
                volatile auto_obj_list& parent;
            };
            
            bool isEmpty() const;
            
            size_t count() const volatile;

            item* getHeadItem() const;
            
            item* getTailItem() const;

            bool swap(item* a, item* b) volatile;

            /**
             * @brief Sorts the list in place: a stable insertion sort that moves items with swap().
             *
             * Each item moves back, one swap at a time, while it must come before the item
             * in front of it, so equal items never pass each other (stable). O(n) comparisons
             * on a list already in order, O(n^2) at worst; no recursion, O(1) extra memory
             * (safe for small MCUs). No STL is used.
             *
             * @tparam Compare Callable type (functor, lambda or function pointer)
             *         supplied by the caller, invoked as `bool cmp(const item& a, const item& b, Data data)`.
             *         Must return true when @p a must come strictly before @p b.
             * @tparam Data Whatever cmp needs to decide; passed by value to every call.
             */
            template <typename Compare, typename Data>
            void sort(Compare cmp, Data data) volatile
            {
                if (!head) return;

                for (item* current = head->next; current; )
                {
                    item* following = current->next;

                    while (current->prev && cmp(*current, *current->prev, data)) swap(current->prev, current);

                    current = following;
                }
            }

            template <typename tp, typename func>
            size_t iterate(func cb) volatile
            {
                size_t iteratedCount = 0;
                for (item* current = head; current; current = current->next)
                {
                    if (cb(static_cast<tp>(*current))) iteratedCount++;
                }
                return iteratedCount;
            }
 
            template <typename tp, typename func>
            bool iterate(func cb, size_t count) volatile
            {
                bool ret = false;
                for (item* current = head; current && count--; current = current->next)
                {
                    if (cb(static_cast<tp>(*current))) { ret = true; }
                }
                return ret;
            }

        protected:
            bool add(item* newItem) volatile;

            bool remove(item* itemToRemove) volatile;

        private:
            item* head = nullptr;
            item* tail = nullptr;
            size_t _count = 0;
    };

    class thread_context;

    // Thread item represents an individual thread with its own stack and execution context.
    class thread_item : public auto_obj_list::item
    {
        public:
            struct st_data
            {
                time lastRunTime = 0;
                ax::timeout timeout = 0;
                time nice = 1;
                State state = State::READY;

                ref* waitingOn = nullptr;
                const char* name = "<unnamed>";
                ax::message message {};
            };

            thread_item(size_t stack_size);

            ~thread_item();

            static bool compare(const item& a, const item& b, const thread_item* data);

            virtual void run() = 0;
            virtual void StackOverflow() {}

            void dump_threads() volatile;

            const char* getName() const;

        protected:
            ssize_t getUsedStackSize() const;
            void setNice(ax::time nice);
            ax::time getNice() const;
            timeout yield(timeout duration = 0);

            timeout wait(ref& reference, message& msg, timeout duration = timeout());
            size_t notify(ref& reference, message msg, size_t count=0, timeout duration = timeout());
            void setName(const char* name);

            size_t usedStackSize = 0;

        private:
            friend class thread_context;

            volatile char* _v_stackPointer =  nullptr; // virtual stack memory pointer
            volatile char* _stk_bottom =  nullptr; // local stack memory pointer
            jmp_buf _register_context = {};

            volatile size_t _stackSize = 0;
            st_data _data;
    };

    class thread_context : public auto_obj_list
    {
        public:

            /* BY DESIGN would never return. If so the system failed to start threads*/
            bool start();

        protected:
            friend class thread_item;

            void save (volatile size_t* stackTop, volatile size_t* vStackPointer, size_t stackSize) volatile;

            void restore (volatile size_t* stackTop, volatile size_t* vStackPointer, size_t stackSize) volatile;

            void resume(thread_item& next, volatile char* caller_marker);

            thread_item* _current = nullptr;
            jmp_buf _top_context = {};
            volatile char* _stk_top = nullptr;

        private:
            bool running = false;
    };

    extern thread_context context;

} // namespace ax   

#endif // ATOMICX_H
