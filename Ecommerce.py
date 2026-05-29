import pandas as pd
import numpy as np
import random
from datetime import datetime, timedelta

num_users = 10000
start_date = datetime(2025, 1, 1)

data = []
event_id = 1

devices = ['mobile', 'desktop']
sources = ['organic', 'paid', 'social']
errors = ['login_error', 'mfa_failed', 'timeout']

for user in range(1, num_users + 1):
    user_id = f"U{user:05d}"
    session_id = f"S{user:05d}"
    
    device = random.choice(devices)
    source = random.choice(sources)
    
    
    base_time = start_date + timedelta(days=random.randint(0, 120),
                                       minutes=random.randint(0, 1440))
    
    # Step 1: Interaction (85%)
    if random.random() < 0.85:
        data.append([event_id, user_id, session_id, base_time,
                     'interacted', 'success', None, device, source, 0])
        event_id += 1
        
        # Step 2: Login attempt (65%)
        if random.random() < 0.65:
            login_time = base_time + timedelta(minutes=random.randint(1,5))
            
            # Error chance (30%)
            if random.random() < 0.30:
                error = random.choice(errors)
                data.append([event_id, user_id, session_id, login_time,
                             'login_attempt', 'failed', error, device, source, 0])
                event_id += 1
            
            else:
                data.append([event_id, user_id, session_id, login_time,
                             'login_attempt', 'success', None, device, source, 0])
                event_id += 1
                
                # Step 3: Purchase (40%)
                if random.random() < 0.40:
                    purchase_time = login_time + timedelta(minutes=random.randint(2,10))
                    amount = round(random.uniform(50, 500), 2)
                    
                    data.append([event_id, user_id, session_id, purchase_time,
                                 'purchase', 'success', None, device, source, amount])
                    event_id += 1

columns = ['event_id','user_id','session_id','event_time','event_type',
           'status','error_type','device','traffic_source','amount']

df = pd.DataFrame(data, columns=columns)

df.to_csv("ecommerce_events_large.csv", index=False)

print("Dataset created successfully!")
print(df.head())