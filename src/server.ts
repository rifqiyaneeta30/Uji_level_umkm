import express, { Request, Response, NextFunction } from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import multer from 'multer';
import db from './config/db';
import cloudinary from './config/cloudinary';

dotenv.config();

const app = express();
const PORT = process.env.PORT || 3000;
const JWT_SECRET = process.env.JWT_SECRET || 'umkm_uji_level';

app.use(cors());
app.use(express.json());

app.get('/', (req: Request, res: Response) => {
    res.json({ message: 'API UMKM Kuliner Berjalan Lancar di Vercel' });
});

const upload = multer({ storage: multer.memoryStorage() });
interface AuthRequest extends Request {
    user?: any;
}

const verifyToken = (req: AuthRequest, res: Response, next: NextFunction): any => {
    const authHeader = req.headers['authorization'];
    const token = authHeader && authHeader.split(' ')[1];
    if (!token) {
        return res.status(401).json({ message: 'Akses ditolak, token tidak ditemukan!' });
    }

    jwt.verify(token, JWT_SECRET, (err, user) => {
        if (err) {
            return res.status(403).json({ message: 'Token tidak valid atau sudah kedaluwarsa!' });
        }
        req.user = user;
        next();
    });
};

const requireAdmin = (req: AuthRequest, res: Response, next: NextFunction): any => {
    if (req.user?.role !== 'admin') {
        return res.status(403).json({ message: 'Akses hanya untuk admin!' });
    }
    next();
};

const getMenuInput = (body: any): { name: string; description: string; price: number; categoryId: number } | null => {
    const name = typeof body.name === 'string' ? body.name.trim() : '';
    const description = typeof body.description === 'string' ? body.description.trim() : '';
    const price = Number(body.price);
    const categoryId = Number(body.category_id);

    if (!name || !Number.isFinite(price) || price < 0 || !Number.isInteger(categoryId) || categoryId <= 0) {
        return null;
    }

    return { name, description, price, categoryId };
};

const getImageMimeType = (file: Express.Multer.File): string | null => {
    const buffer = file.buffer;
    if (buffer.length >= 3 && buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
        return 'image/jpeg';
    }
    if (buffer.length >= 8 && buffer.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) {
        return 'image/png';
    }
    if (buffer.length >= 6 && ['GIF87a', 'GIF89a'].includes(buffer.subarray(0, 6).toString('ascii'))) {
        return 'image/gif';
    }
    if (buffer.length >= 12 && buffer.subarray(0, 4).toString('ascii') === 'RIFF' && buffer.subarray(8, 12).toString('ascii') === 'WEBP') {
        return 'image/webp';
    }
    if (buffer.length >= 2 && buffer.subarray(0, 2).toString('ascii') === 'BM') {
        return 'image/bmp';
    }
    if (file.mimetype.startsWith('image/')) {
        return file.mimetype;
    }
    return null;
};

const uploadMenuImage = async (file?: Express.Multer.File): Promise<string | null> => {
    if (!file) {
        return null;
    }

    const mimeType = getImageMimeType(file);
    if (!mimeType) {
        throw new Error('File harus berupa gambar!');
    }
    const b64 = Buffer.from(file.buffer).toString('base64');
    const dataURI = `data:${mimeType};base64,${b64}`;
    const uploadResponse = await cloudinary.uploader.upload(dataURI, {
        folder: 'umkm_menus'
    });
    return uploadResponse.secure_url;
};

app.post('/register', async (req: Request, res: Response): Promise<any> => {
    try {
        const { username, email, password, role } = req.body;
        if (role !== 'admin' && role !== 'customer') {
            return res.status(400).json({ message: 'Role harus admin atau customer!' });
        }
        const salt = await bcrypt.genSalt(10);
        const hashedPassword = await bcrypt.hash(password, salt);
        const query = 'INSERT INTO users (username, email, password, role) VALUES (?, ?, ?, ?)';
        db.query(query, [username, email, hashedPassword, role], (err, result: any) => {
            if (err) {
                if (err.code === 'ER_DUP_ENTRY') {
                    return res.status(409).json({ message: 'Email atau username sudah terdaftar!' });
                }
                return res.status(500).json({ message: 'Registrasi gagal. Silakan coba lagi.' });
            }
            res.status(201).json({ message: 'Registrasi berhasil!', userId: result.insertId });
        });
    } catch (err: any) {
        res.status(500).json({ error: err.message });
    }
});

app.post('/login', (req: Request, res: Response): any => {
    const { email, password, role } = req.body;
    const query = 'SELECT * FROM users WHERE email = ?';
    db.query(query, [email], async (err, results: any) => {
        if (err) {
            return res.status(500).json({ error: err.message });
        }

        if (results.length === 0) {
            return res.status(404).json({ message: 'Email tidak ditemukan!' });
        }

        const user = results[0];
        const isMatch = await bcrypt.compare(password, user.password);
        if (!isMatch) {
            return res.status(400).json({ message: 'Password salah!' });
        }

        if (user.role !== role) {
            return res.status(403).json({ message: 'Role akun tidak sesuai dengan pilihan!' });
        }

        const token = jwt.sign(
            { id: user.id, email: user.email, username: user.username, role: user.role },
            JWT_SECRET,
            { expiresIn: '1d' }
        );

        res.json({
            message: 'Login berhasil!',
            token: token,
            user: { id: user.id, username: user.username, email: user.email, role: user.role }
        });
    });
});

app.get('/profile', verifyToken, (req: AuthRequest, res: Response) => {
    res.json({
        message: 'Akses disetujui!',
        user: req.user
    });
});

app.get('/users', verifyToken, (req: AuthRequest, res: Response): any => {
    const query = 'SELECT id, username, email, profile_picture, role, created_at FROM users';
    db.query(query, (err, results: any) => {
        if (err) {
            return res.status(500).json({ error: err.message });
        }
        res.json({
            message: 'Berhasil mengambil semua data user!',
            data: results
        });
    });
});

app.get('/categories', (req: Request, res: Response): any => {
    const query = 'SELECT * FROM categories';
    db.query(query, (err, results: any) => {
        if (err) {
            return res.status(500).json({ error: err.message });
        }
        res.json({
            message: 'Berhasil mengambil data kategori!',
            data: results
        });
    });
});

app.get('/menus', (req: Request, res: Response): any => {
    const query = `
        SELECT menus.*, menus.image AS image_url, categories.name AS category_name
        FROM menus
        LEFT JOIN categories ON categories.id = menus.category_id
        ORDER BY menus.id
    `;
    db.query(query, (err, results: any) => {
        if (err) {
            return res.status(500).json({ error: err.message });
        }
        res.json({
            message: 'Berhasil mengambil semua data menu!',
            data: results
        });
    });
});

app.post('/menus', verifyToken, requireAdmin, upload.single('photo'), async (req: AuthRequest, res: Response): Promise<any> => {
    if (req.file && !getImageMimeType(req.file)) {
        return res.status(400).json({ message: 'File harus berupa gambar!' });
    }

    try {
        const menu = getMenuInput(req.body);
        if (!menu) {
            return res.status(400).json({ message: 'Nama, harga, atau kategori menu tidak valid!' });
        }

        const imageUrl = await uploadMenuImage(req.file);
        const query = 'INSERT INTO menus (name, description, price, category_id, image) VALUES (?, ?, ?, ?, ?)';
        db.query(query, [menu.name, menu.description, menu.price, menu.categoryId, imageUrl], (err, result: any) => {
            if (err) {
                return res.status(500).json({ error: err.message });
            }
            res.status(201).json({
                message: 'Menu berhasil ditambahkan!',
                menuId: result.insertId
            });
        });
    } catch (err: any) {
        res.status(500).json({ error: err.message });
    }
});

app.put('/menus/:id', verifyToken, requireAdmin, upload.single('photo'), async (req: AuthRequest, res: Response): Promise<any> => {
    if (req.file && !getImageMimeType(req.file)) {
        return res.status(400).json({ message: 'File harus berupa gambar!' });
    }

    try {
        const menu = getMenuInput(req.body);
        const menuId = Number(req.params.id);
        if (!menu || !Number.isInteger(menuId) || menuId <= 0) {
            return res.status(400).json({ message: 'ID, nama, harga, atau kategori menu tidak valid!' });
        }

        const imageUrl = await uploadMenuImage(req.file);
        const query = `
            UPDATE menus
            SET name = ?, description = ?, price = ?, category_id = ?, image = COALESCE(?, image)
            WHERE id = ?
        `;
        db.query(query, [menu.name, menu.description, menu.price, menu.categoryId, imageUrl, menuId], (err, result: any) => {
            if (err) {
                return res.status(500).json({ error: err.message });
            }
            if (result.affectedRows === 0) {
                db.query('SELECT id FROM menus WHERE id = ?', [menuId], (checkErr, rows: any) => {
                    if (checkErr) {
                        return res.status(500).json({ error: checkErr.message });
                    }
                    if (rows.length === 0) {
                        return res.status(404).json({ message: 'Menu tidak ditemukan!' });
                    }
                    res.json({ message: 'Menu berhasil diperbarui!' });
                });
                return;
            }
            res.json({ message: 'Menu berhasil diperbarui!' });
        });
    } catch (err: any) {
        res.status(500).json({ error: err.message });
    }
});

app.delete('/menus/:id', verifyToken, requireAdmin, (req: AuthRequest, res: Response): any => {
    const menuId = Number(req.params.id);
    if (!Number.isInteger(menuId) || menuId <= 0) {
        return res.status(400).json({ message: 'ID menu tidak valid!' });
    }

    db.query('DELETE FROM menus WHERE id = ?', [menuId], (err, result: any) => {
        if (err) {
            return res.status(500).json({ error: err.message });
        }
        if (result.affectedRows === 0) {
            return res.status(404).json({ message: 'Menu tidak ditemukan!' });
        }
        res.json({ message: 'Menu berhasil dihapus!' });
    });
});

app.post('/profile/upload-photo', verifyToken, upload.single('photo'), async (req: AuthRequest, res: Response): Promise<any> => {
    try {
        const userId = req.user.id;

        if (!req.file) {
            return res.status(400).json({ message: 'Tidak ada file gambar yang di-upload!' });
        }

        const b64 = Buffer.from(req.file.buffer).toString('base64');
        let dataURI = `data:${req.file.mimetype};base64,${b64}`;

        const uploadResponse = await cloudinary.uploader.upload(dataURI, {
            folder: 'umkm_profiles'
        });

        const imageUrl = uploadResponse.secure_url;

        const query = 'UPDATE users SET profile_picture = ? WHERE id = ?';
        db.query(query, [imageUrl, userId], (err) => {
            if (err) {
                return res.status(500).json({ error: err.message });
            }
            res.json({
                message: 'Foto berhasil di-upload ke Cloudinary!',
                profile_picture_url: imageUrl
            });
        });
    } catch (err: any) {
        res.status(500).json({ error: err.message });
    }
});

app.listen(PORT, () => {
    console.log(`Server UMKM berjalan di http://localhost:${PORT}`);
});