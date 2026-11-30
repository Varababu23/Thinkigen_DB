import datetime

today = datetime.date(2026, 11, 19)
print(f"Today is: {today.strftime('%A, %Y-%m-%d')}")

# Monday of current week
monday = today - datetime.timedelta(days=3)
print(f"Monday is: {monday.strftime('%A, %Y-%m-%d')}")

for d in range(12):
    if d < 6:
        dt = monday + datetime.timedelta(days=d)
    else:
        dt = monday + datetime.timedelta(days=d + 1)
    status = 'PAST' if dt < today else ('TODAY' if dt == today else 'FUTURE')
    print(f"Day {d:2d}: {dt.strftime('%Y-%m-%d (%a)')} -> {status}")
