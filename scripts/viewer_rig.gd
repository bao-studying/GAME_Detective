extends CharacterBody3D
## Giá đỡ cho DetectiveModel trong trình xem nhân vật (scenes/dev/character_viewer.tscn).
## DetectiveModel đọc vận tốc của CharacterBody3D cha để chạy và nghe tín hiệu đèn pin,
## nên giá đỡ này chỉ cần có đúng hai thứ đó: velocity do trình xem đặt, và tín hiệu flashlight_toggled.

signal flashlight_toggled(on: bool)
